unit DragLint.Plugin.LiveMetrics;

{ drag-lint 1.56 -- lane PLUG, gap G-54: live metrics for the routine under the caret.
  The numbers are the `metrics` verb's routine rows (DRagLint.Query.Metrics, read from
  symbol_facts by the engine, read-only): one engine run per file and index state, cached here;
  the caret only picks a row. Nothing is reindexed or measured from the buffer. No VCL. }

interface

type
  /// <summary>One routine row of `metrics --level routine --json`.</summary>
  TRoutineMetric = record
    /// <summary>Qualified routine name.</summary>
    Name: string;
    /// <summary>First line of the implementation (its heading), 1-based.</summary>
    Line: Integer;
    /// <summary>Body span in lines (impl_end_line - impl_start_line + 1).</summary>
    Lines: Integer;
    /// <summary>symbol_facts.cyclomatic.</summary>
    Cyclomatic: Integer;
    /// <summary>symbol_facts.body_loc.</summary>
    BodyLoc: Integer;
  end;

  /// <summary>Receives one file's routine rows on the MAIN thread.</summary>
  TLiveMetricsDone = reference to procedure(const pFilePath: string);

/// <summary>The engine command line that lists one file's routine rows.</summary>
/// <param name="pExePath">drag-lint.exe.</param>
/// <param name="pDbPath">The project index; not empty.</param>
/// <param name="pFilePath">The file, as the IDE names it (an --in path prefix).</param>
/// <returns>'"exe" metrics --db "db" --level routine --in "file" --top 0 --json'.</returns>
function LiveMetricsCmdLine(const pExePath, pDbPath, pFilePath: string): string;  // dl:ok unused-public-symbol@1e28 -- REVIEWED 2026-11-27 P57: public for tests\PlugPanelTests.dpr, which tests it without the IDE

/// <summary>Reads the routine rows of a `metrics --json` answer.</summary>
/// <param name="pOutput">The engine's output; text before the first '{' and after the last '}' is skipped.</param>
/// <returns>The rows; empty when the answer is no metrics JSON.</returns>
function ParseRoutineMetrics(const pOutput: string): TArray<TRoutineMetric>;  // dl:ok unused-public-symbol@b322 -- REVIEWED 2026-11-27 P57: public for tests\PlugPanelTests.dpr, which tests it without the IDE

/// <summary>The innermost routine whose body spans a line.</summary>
/// <param name="pRows">Routine rows of one file.</param>
/// <param name="pLine">1-based caret line.</param>
/// <returns>Index into pRows of the row with the smallest span holding pLine; -1 when none.</returns>
function RoutineAtLine(const pRows: TArray<TRoutineMetric>; pLine: Integer): Integer;  // dl:ok unused-public-symbol@e6db -- REVIEWED 2026-11-27 P57: public for tests\PlugPanelTests.dpr, which tests it without the IDE

/// <summary>The one-line text the panel shows for a caret line.</summary>
/// <param name="pRows">Routine rows of one file.</param>
/// <param name="pLine">1-based caret line.</param>
/// <returns>'TFoo.Bar: 42 lines, cyclomatic 7' (body_loc lines); '' when the caret is in no routine.</returns>
function LiveMetricsText(const pRows: TArray<TRoutineMetric>; pLine: Integer): string;

/// <summary>The cached rows of a file, fetched in the background when missing or stale.</summary>
/// <param name="pExePath">drag-lint.exe.</param>
/// <param name="pDbPath">The project index; '' answers nothing.</param>
/// <param name="pFilePath">The file under the caret.</param>
/// <param name="pRows">The rows known now (possibly of the previous index state).</param>
/// <param name="pDone">Called on the main thread when a fetch this call started has answered.</param>
/// <returns>True when pRows is current for the index as it is on disk now.</returns>
/// <remarks>Main thread only. One engine run per file and index state (the index file's and its
/// -wal's last write time); a caret move inside a cached file runs nothing. The fetch thread is owned here:
/// its answer is queued on the thread itself, so freeing it (finalization, after WaitFor) removes an answer
/// that has not run yet -- an unloaded package never runs queued code.</remarks>
function LiveMetricsFor(const pExePath, pDbPath, pFilePath: string; out pRows: TArray<TRoutineMetric>;
  const pDone: TLiveMetricsDone): Boolean;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, System.IOUtils, System.Generics.Collections,
  DragLint.Plugin.ProcRun, DragLint.Plugin.Telemetry,
  DRagLint.Core.ThreadJoin; { v1.62 SHUTDOWN-AV: JoinOrPin }

const
  /// <summary>Longest wait for one file's metrics answer.</summary>
  LIVE_METRICS_TIMEOUT_MS = 30000;
  /// <summary>v1.62 SHUTDOWN-AV: the whole unload waits at most this long for
  /// every pending fetch together (it waited 30 s PER fetch, then
  /// TThread.Destroy waited again without a bound).</summary>
  LIVE_METRICS_STOP_MS = 2000;

type
  TCachedRows = record
    Stamp: string;
    Rows: TArray<TRoutineMetric>;
  end;

  { One engine run. Not FreeOnTerminate: LiveMetricsFor frees it once its answer was delivered, the
    finalization after its wait -- TThread.Destroy then drops a queued answer that never ran. }
  TLiveMetricsFetch = class(TThread)
  private
    FCmd, FKey, FStamp, FFilePath: string;
    FDone     : TLiveMetricsDone;
    FDelivered: Boolean; { main thread only }
    procedure Deliver(const pRows: TArray<TRoutineMetric>);
  protected
    procedure Execute; override;
  end;

var
  GCache: TDictionary<string, TCachedRows> = nil;
  GInFlight: TDictionary<string, Boolean> = nil;
  GFetches: TObjectList<TLiveMetricsFetch> = nil;

function LiveMetricsCmdLine(const pExePath, pDbPath, pFilePath: string): string;
begin
  Result:= Format('"%s" metrics --db "%s" --level routine --in "%s" --top 0 --json', [pExePath, pDbPath, pFilePath]);
end;

function ParseRoutineMetrics(const pOutput: string): TArray<TRoutineMetric>;
var
  LStart: Integer;
  LRoot : TJSONValue;
  LRows : TJSONArray;
  LRow  : TJSONValue;
  LOne  : TRoutineMetric;
begin
  Result:= nil;
  LStart:= JsonDocStart(pOutput); { skip stderr notes, which may themselves hold a brace }
  if LStart = 0 then Exit;
  LRoot:= TJSONObject.ParseJSONValue(Copy(pOutput, LStart, LastDelimiter('}', pOutput) - LStart + 1));
  try
    if (LRoot is not TJSONObject) or ((LRoot as TJSONObject).GetValue('routines') is not TJSONArray) then Exit;
    LRows:= (LRoot as TJSONObject).GetValue('routines') as TJSONArray;
    for LRow in LRows do
    begin
      LOne.Name:= LRow.GetValue<string>('name', '');
      LOne.Line:= LRow.GetValue<Integer>('line', 0);
      LOne.Lines:= LRow.GetValue<Integer>('lines', 0);
      LOne.Cyclomatic:= LRow.GetValue<Integer>('cyclomatic', 0);
      LOne.BodyLoc:= LRow.GetValue<Integer>('body_loc', 0);
      Result:= Result + [LOne];
    end;
  finally
    LRoot.Free;
  end;
end;

function RoutineAtLine(const pRows: TArray<TRoutineMetric>; pLine: Integer): Integer;
var
  LIndex: Integer;
begin
  Result:= -1;
  for LIndex:= 0 to High(pRows) do
    if (pRows[LIndex].Lines > 0) and (pLine >= pRows[LIndex].Line) and
      (pLine < pRows[LIndex].Line + pRows[LIndex].Lines) and
      ((Result < 0) or (pRows[LIndex].Lines < pRows[Result].Lines)) then
      Result:= LIndex;
end;

function LiveMetricsText(const pRows: TArray<TRoutineMetric>; pLine: Integer): string;
var
  LAt: Integer;
begin
  LAt:= RoutineAtLine(pRows, pLine);
  if LAt < 0 then Exit('');
  Result:= Format('%s: %d lines, cyclomatic %d', [pRows[LAt].Name, pRows[LAt].BodyLoc, pRows[LAt].Cyclomatic]);
end;

{ The index state a cache entry was read from: last write of the index and of its -wal. }
function IndexStamp(const pDbPath: string): string;
var
  LWal: string;
begin
  Result:= '';
  if TFile.Exists(pDbPath) then Result:= FloatToStr(TFile.GetLastWriteTime(pDbPath), TFormatSettings.Invariant);
  LWal:= pDbPath + '-wal';
  if TFile.Exists(LWal) then Result:= Result + '|' + FloatToStr(TFile.GetLastWriteTime(LWal), TFormatSettings.Invariant);
end;

function LiveMetricsFor(const pExePath, pDbPath, pFilePath: string; out pRows: TArray<TRoutineMetric>;
  const pDone: TLiveMetricsDone): Boolean;
var
  LKey, LStamp, LCmd: string;
  LCached: TCachedRows;
begin
  pRows:= nil;
  if (pDbPath = '') or (pExePath = '') or (pFilePath = '') then Exit(False);
  if GCache = nil then GCache:= TDictionary<string, TCachedRows>.Create;
  if GInFlight = nil then GInFlight:= TDictionary<string, Boolean>.Create;
  LKey:= LowerCase(pDbPath) + '|' + LowerCase(pFilePath);
  LStamp:= IndexStamp(pDbPath);
  if GCache.TryGetValue(LKey, LCached) then
  begin
    pRows:= LCached.Rows;
    if LCached.Stamp = LStamp then Exit(True);
  end;
  Result:= False;
  if GFetches = nil then GFetches:= TObjectList<TLiveMetricsFetch>.Create(True);
  for var LIndex:= GFetches.Count - 1 downto 0 do
    if GFetches[LIndex].FDelivered then GFetches.Delete(LIndex); { finished: Execute returned before its Queue ran }
  if GInFlight.ContainsKey(LKey) then Exit;
  GInFlight.Add(LKey, True);
  LCmd:= LiveMetricsCmdLine(pExePath, pDbPath, pFilePath);
  var LFetch: TLiveMetricsFetch:= TLiveMetricsFetch.Create(True);
  LFetch.FreeOnTerminate:= False;
  LFetch.FCmd     := LCmd;
  LFetch.FKey     := LKey;
  LFetch.FStamp   := LStamp;
  LFetch.FFilePath:= pFilePath;
  LFetch.FDone    := pDone;
  GFetches.Add(LFetch);
  LFetch.Start;
end;

procedure TLiveMetricsFetch.Execute;
var
  LOutput: string;
  LRows  : TArray<TRoutineMetric>;
begin
  try
    RunCaptureStdout(FCmd, LOutput, LIVE_METRICS_TIMEOUT_MS);
    LRows:= ParseRoutineMetrics(LOutput);
  except
    on E: Exception do
    begin
      DLT('metrics', 'live metrics fetch raised: ' + E.Message);
      LRows:= nil;
    end;
  end;
  { bound to Self, not nil: Destroy removes the entry if it has not run }
  Queue(
    procedure
    begin
      Deliver(LRows);
    end);
end;

procedure TLiveMetricsFetch.Deliver(const pRows: TArray<TRoutineMetric>);
var
  LEntry: TCachedRows;
begin
  FDelivered:= True;
  if (GCache = nil) or (GInFlight = nil) then Exit;
  LEntry.Stamp:= FStamp;
  LEntry.Rows := pRows;
  GCache.AddOrSetValue(FKey, LEntry);
  GInFlight.Remove(FKey);
  if Assigned(FDone) then FDone(FFilePath);
end;

initialization

finalization
  { v1.63 SHUT2: bracketed in the telemetry log -- a BEGIN with no END names where a shutdown died }
  DLT('teardown', 'LiveMetrics: finalization BEGIN');
  if GFetches <> nil then
  begin
    { JoinOrPin, not WaitFor: WaitFor on the main thread pumps queued answers
      (CheckSynchronize). One shared deadline; a fetch still running at it is
      EXTRACTED (abandoned with the BPL pinned), never freed: TThread.Destroy
      would wait on it again with no bound. }
    var LDeadline: UInt64:= GetTickCount64 + LIVE_METRICS_STOP_MS;
    for var LIndex:= GFetches.Count - 1 downto 0 do
    begin
      var LNow: UInt64:= GetTickCount64;
      var LLeft: Cardinal:= if LNow >= LDeadline then 0 else Cardinal(LDeadline - LNow);
      if not JoinOrPin(GFetches[LIndex], LLeft, 'live metrics fetch') then GFetches.Extract(GFetches[LIndex]);
    end;
  end;
  FreeAndNil(GFetches); { frees each finished fetch: a queued answer that has not run is removed with it }
  FreeAndNil(GInFlight);
  FreeAndNil(GCache);

  DLT('teardown', 'LiveMetrics: finalization END');
end.
