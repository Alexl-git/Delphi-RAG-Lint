unit DLT.Results;

/// <summary>The ONE append-only results file every DLTester (and the PowerShell battery)
/// writes to (PLAN-dltester-temp-hygiene-and-progress section 2).</summary>
/// <remarks>One tab-separated line per test:
/// ISO8601, runId, exe, area, fixture.test, PASS|FAIL|SKIP, ms, message (one line, at most
/// 200 characters). A run is framed by a RUN-START line and a
/// RUN-END line whose message is `total=N pass=N fail=N skip=N ms=N exit=N`.
/// DTEST-PARITY P4 (GATE-B): a tester's test lines carry two more columns after the message,
/// engine_spawns (children started through DLT.Process during the test) and engine_inproc
/// (in-process TDLEngine.Run calls), and its RUN-START message ends ` engine=inproc|exe`.
/// Readers accept 8 or 10 columns: the PowerShell battery and the counter-less overloads write 8.
/// Detail past 200 characters goes to failures.log beside the file, at most 4 KB per test.
/// Every append holds an exclusive lock on the file (several testers may run at once).
/// Rotation: past 20 MB the file is renamed results-&lt;date&gt;.tsv; the newest 3 are kept.
/// Path: DLTESTER_RESULTS, else &lt;DLT.Temp base&gt;\results.tsv.</remarks>

interface

uses
  System.SysUtils;

type
  /// <summary>Outcome column of a results line.</summary>
  TDLOutcome = (doPass, doFail, doSkip);

  /// <summary>Appends results lines under a file lock; rotates the file when it grows.</summary>
  /// <remarks>Stateless between calls besides the configured path, run id and exe name;
  /// safe to use from several threads and several processes.</remarks>
  TDLResultsWriter = class  // dl:ok high-response@aa45 -- REVIEWED 2026-12-08 GATE-B: RFC 51 from the counter overloads beside the 8-column ones; the writer stays one append-only file contract
  private
    FPath: string;
    FRunId: string;
    FExe: string;
    FRotateBytes: Int64;
    FKeepRotated: Integer;
    class var FTaken: string; { the path of this run, once TakePath was called }
    procedure AppendRaw(const pPath, pText: string);
    procedure RotateIfDue;
    procedure WriteDetail(const pName, pMessage: string);
  public
    /// <summary>A writer for one run.</summary>
    /// <param name="pPath">results.tsv path; its folder is created when missing.</param>
    /// <param name="pRunId">The run id written in column 2.</param>
    /// <param name="pExe">The exe name written in column 3.</param>
    constructor Create(const pPath, pRunId, pExe: string);
    /// <summary>The default results path: DLTESTER_RESULTS, else &lt;pBase&gt;\results.tsv.</summary>
    /// <param name="pBase">The DLT.Temp base folder.</param>
    /// <returns>Absolute path.</returns>
    class function DefaultPath(const pBase: string): string;
    /// <summary>The results path of this run; DLTESTER_RESULTS then names pChildren for everything that this process starts.</summary>
    /// <param name="pBase">The DLT.Temp base folder.</param>
    /// <param name="pChildren">Where a tester that a test starts writes its rows, when the test does not say it.</param>
    /// <returns>Absolute path; DefaultPath answers the same from now on.</returns>
    /// <remarks>For the logger of the run: rows of other runs in the evidence of this one are wrong. An empty variable is not enough, a tester with
    /// the same base would take the same file.</remarks>
    class function TakePath(const pBase, pChildren: string): string;
    /// <summary>Formats one results line (no line end).</summary>
    /// <param name="pWhen">Timestamp (written ISO8601, local time with offset).</param>
    /// <param name="pRunId">Run id.</param>
    /// <param name="pExe">Exe name.</param>
    /// <param name="pArea">Area (DUnitX category) or '-'.</param>
    /// <param name="pName">fixture.test, or RUN-START / RUN-END.</param>
    /// <param name="pOutcome">PASS / FAIL / SKIP column text.</param>
    /// <param name="pMs">Elapsed milliseconds.</param>
    /// <param name="pMessage">Free text: tabs and line breaks become spaces, cut to 200 characters.</param>
    /// <returns>The tab-separated line.</returns>
    class function FormatLine(pWhen: TDateTime; const pRunId, pExe, pArea, pName, pOutcome: string;
      pMs: Int64; const pMessage: string): string; overload;
    /// <summary>Formats one 10-column results line: the 8 columns, then engine_spawns and engine_inproc.</summary>
    /// <param name="pWhen">Timestamp.</param>
    /// <param name="pRunId">Run id.</param>
    /// <param name="pExe">Exe name.</param>
    /// <param name="pArea">Area or '-'.</param>
    /// <param name="pName">fixture.test.</param>
    /// <param name="pOutcome">PASS / FAIL / SKIP.</param>
    /// <param name="pMs">Elapsed milliseconds.</param>
    /// <param name="pMessage">Free text, flattened as in the 8-column form.</param>
    /// <param name="pSpawns">Children the test started through DLT.Process.</param>
    /// <param name="pInProc">In-process engine runs the test made.</param>
    /// <returns>The tab-separated line.</returns>
    class function FormatLine(pWhen: TDateTime; const pRunId, pExe, pArea, pName, pOutcome: string;
      pMs: Int64; const pMessage: string; pSpawns, pInProc: Int64): string; overload;
    /// <summary>The message column as written: one line, at most 200 characters.</summary>
    /// <param name="pMessage">Raw message.</param>
    /// <returns>The flattened, capped text.</returns>
    class function OneLine(const pMessage: string): string;
    /// <summary>Appends the RUN-START line (total = tests the run will execute).</summary>
    /// <param name="pTotal">Active test count.</param>
    procedure RunStart(pTotal: Integer); overload;
    /// <summary>Appends the RUN-START line with the engine mode: message `total=N pid=N engine=M`.</summary>
    /// <param name="pTotal">Active test count.</param>
    /// <param name="pEngineMode">'inproc' or 'exe' (TDLEngine.ModeText); P4 reads only exe-mode runs.</param>
    procedure RunStart(pTotal: Integer; const pEngineMode: string); overload;
    /// <summary>Appends one test's line; a message past 200 characters also goes to failures.log (4 KB cap).</summary>
    /// <param name="pArea">Area / category.</param>
    /// <param name="pName">fixture.test.</param>
    /// <param name="pOutcome">The outcome.</param>
    /// <param name="pMs">Elapsed ms.</param>
    /// <param name="pMessage">Message (failure text for a FAIL).</param>
    procedure TestLine(const pArea, pName: string; pOutcome: TDLOutcome; pMs: Int64; const pMessage: string); overload;
    /// <summary>Appends one test's 10-column line (engine_spawns, engine_inproc); failures.log as the 8-column form.</summary>
    /// <param name="pArea">Area / category.</param>
    /// <param name="pName">fixture.test.</param>
    /// <param name="pOutcome">The outcome.</param>
    /// <param name="pMs">Elapsed ms.</param>
    /// <param name="pMessage">Message.</param>
    /// <param name="pSpawns">Children the test started through DLT.Process.</param>
    /// <param name="pInProc">In-process engine runs the test made.</param>
    procedure TestLine(const pArea, pName: string; pOutcome: TDLOutcome; pMs: Int64; const pMessage: string;
      pSpawns, pInProc: Int64); overload;
    /// <summary>Appends the RUN-END line.</summary>
    /// <param name="pTotal">Tests executed.</param>
    /// <param name="pPass">Passed.</param>
    /// <param name="pFail">Failed or errored.</param>
    /// <param name="pSkip">Ignored.</param>
    /// <param name="pMs">Run wall-clock ms.</param>
    /// <param name="pExit">The exit code the tester returns.</param>
    procedure RunEnd(pTotal, pPass, pFail, pSkip: Integer; pMs: Int64; pExit: Integer);
    /// <summary>The results file.</summary>
    property Path: string read FPath;
    /// <summary>Rotation threshold in bytes (default 20 MB; tests lower it).</summary>
    property RotateBytes: Int64 read FRotateBytes write FRotateBytes;
    /// <summary>Rotated files kept (default 3).</summary>
    property KeepRotated: Integer read FKeepRotated write FKeepRotated;
  end;

const
  /// <summary>Longest message column (plan: 200).</summary>
  DLT_RESULT_MSG_MAX = 200;
  /// <summary>failures.log cap per test, in bytes (plan: 4 KB).</summary>
  DLT_FAILURE_DETAIL_MAX = 4096;
  /// <summary>Rotation threshold (plan: 20 MB).</summary>
  DLT_RESULTS_ROTATE_BYTES = 20 * 1024 * 1024;
  /// <summary>Rotated files kept (plan: the last 3).</summary>
  DLT_RESULTS_KEEP = 3;
  /// <summary>Outcome column texts.</summary>
  DLT_OUTCOME_TEXT: array[TDLOutcome] of string = ('PASS', 'FAIL', 'SKIP');

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.IOUtils,
  System.DateUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.Temp;

const
  PATH_ENV = 'DLTESTER_RESULTS';
  LOCK_TRIES = 300;
  LOCK_RETRY_MS = 20;
  TAB = #9;
  CRLF = #13#10;
  CUT_NOTE = ' [cut at 4 KB]';

constructor TDLResultsWriter.Create(const pPath, pRunId, pExe: string);
begin
  inherited Create;
  FPath:= TPath.GetFullPath(pPath);
  FRunId:= pRunId;
  FExe:= pExe;
  FRotateBytes:= DLT_RESULTS_ROTATE_BYTES;
  FKeepRotated:= DLT_RESULTS_KEEP;
  TDLTemp.EnsureDir(ExtractFileDir(FPath)); { INTFIX-167: parallel shards create the same results folder }
end;

class function TDLResultsWriter.DefaultPath(const pBase: string): string;
begin
  if FTaken <> '' then Exit(FTaken);
  Result:= GetEnvironmentVariable(PATH_ENV);
  if Result = '' then Result:= TPath.Combine(pBase, 'results.tsv');
  Result:= TPath.GetFullPath(Result);
end;

class function TDLResultsWriter.TakePath(const pBase, pChildren: string): string;
begin
  FTaken:= '';
  FTaken:= DefaultPath(pBase);
  SetEnvironmentVariable(PATH_ENV, PChar(pChildren));
  Result:= FTaken;
end;

class function TDLResultsWriter.OneLine(const pMessage: string): string;
begin
  var SB: TStringBuilder:= TStringBuilder.Create(Length(pMessage));
  try
    var Prev: Char:= #0;
    for var C: Char in pMessage do
    begin
      if not ((C = #10) and (Prev = #13)) then { CRLF = one space }
        SB.Append(if CharInSet(C, [#13, #10, #9]) then ' ' else C);
      Prev:= C;
    end;
    Result:= SB.ToString.Trim;
  finally
    SB.Free;
  end;
  if Length(Result) > DLT_RESULT_MSG_MAX then Result:= Copy(Result, 1, DLT_RESULT_MSG_MAX);
end;

class function TDLResultsWriter.FormatLine(pWhen: TDateTime; const pRunId, pExe, pArea, pName, pOutcome: string;  // dl:ok too-many-parameters@81e1 -- REVIEWED 2026-12-03 DTEST-HYG: one parameter per column of the plan's 8-column line, in column order
  pMs: Int64; const pMessage: string): string;
begin
  Result:= DateToISO8601(pWhen, False) + TAB + pRunId + TAB + pExe + TAB + pArea + TAB + pName + TAB
    + pOutcome + TAB + IntToStr(pMs) + TAB + OneLine(pMessage);
end;

class function TDLResultsWriter.FormatLine(pWhen: TDateTime; const pRunId, pExe, pArea, pName, pOutcome: string;  // dl:ok too-many-parameters@0f29 -- REVIEWED 2026-12-08 GATE-B: one parameter per column of the 10-column line, in column order
  pMs: Int64; const pMessage: string; pSpawns, pInProc: Int64): string;
begin
  Result:= FormatLine(pWhen, pRunId, pExe, pArea, pName, pOutcome, pMs, pMessage)
    + TAB + IntToStr(pSpawns) + TAB + IntToStr(pInProc);
end;

procedure TDLResultsWriter.AppendRaw(const pPath, pText: string);
var
  H: THandle;
  Written: DWORD;
begin
  H:= INVALID_HANDLE_VALUE;
  for var I: Integer:= 1 to LOCK_TRIES do
  begin
    { share 0 = the lock: a second writer gets ERROR_SHARING_VIOLATION and retries }
    H:= CreateFile(PChar(pPath), FILE_APPEND_DATA, 0, nil, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
    if H <> INVALID_HANDLE_VALUE then Break;
    if GetLastError <> ERROR_SHARING_VIOLATION then RaiseLastOSError;
    Sleep(LOCK_RETRY_MS);
  end;
  if H = INVALID_HANDLE_VALUE then raise EInOutError.Create('DLT.Results: ' + pPath + ' stayed locked');
  try
    var B: TBytes:= TEncoding.UTF8.GetBytes(pText);
    if (Length(B) > 0) and not WriteFile(H, B[0], Length(B), Written, nil) then RaiseLastOSError;
  finally
    CloseHandle(H);
  end;
end;

procedure TDLResultsWriter.RotateIfDue;
begin
  if not TFile.Exists(FPath) or (TFile.GetSize(FPath) < FRotateBytes) then Exit;
  var Dir: string:= ExtractFileDir(FPath);
  var Stem: string:= TPath.GetFileNameWithoutExtension(FPath);
  var Target: string:= TPath.Combine(Dir, Format('%s-%s.tsv', [Stem, FormatDateTime('yyyymmdd"-"hhnnsszzz', Now)]));
  { Another tester may rotate at the same moment: losing the race is fine. }
  if not MoveFile(PChar(FPath), PChar(Target)) then Exit;
  var Old: TArray<string>:= TDirectory.GetFiles(Dir, Stem + '-*.tsv');
  TArray.Sort<string>(Old, TStringComparer.Ordinal);
  for var I: Integer:= 0 to Length(Old) - FKeepRotated - 1 do
    try
      TFile.Delete(Old[I]);
    except
      on E: Exception do Writeln(ErrOutput, 'DLT.Results: could not delete ', Old[I], ' -- ', E.Message);
    end;
end;

procedure TDLResultsWriter.RunStart(pTotal: Integer);
begin
  RotateIfDue;
  AppendRaw(FPath, FormatLine(Now, FRunId, FExe, '-', 'RUN-START', '-', 0, Format('total=%d pid=%d', [pTotal, GetCurrentProcessId])) + CRLF);
end;

procedure TDLResultsWriter.RunStart(pTotal: Integer; const pEngineMode: string);
begin
  RotateIfDue;
  AppendRaw(FPath, FormatLine(Now, FRunId, FExe, '-', 'RUN-START', '-', 0,
    Format('total=%d pid=%d engine=%s', [pTotal, GetCurrentProcessId, pEngineMode])) + CRLF);
end;

procedure TDLResultsWriter.TestLine(const pArea, pName: string; pOutcome: TDLOutcome; pMs: Int64; const pMessage: string);
begin
  AppendRaw(FPath, FormatLine(Now, FRunId, FExe, pArea, pName, DLT_OUTCOME_TEXT[pOutcome], pMs, pMessage) + CRLF);
  WriteDetail(pName, pMessage);
end;

procedure TDLResultsWriter.TestLine(const pArea, pName: string; pOutcome: TDLOutcome; pMs: Int64; const pMessage: string;
  pSpawns, pInProc: Int64);
begin
  AppendRaw(FPath, FormatLine(Now, FRunId, FExe, pArea, pName, DLT_OUTCOME_TEXT[pOutcome], pMs, pMessage,
    pSpawns, pInProc) + CRLF);
  WriteDetail(pName, pMessage);
end;

procedure TDLResultsWriter.WriteDetail(const pName, pMessage: string);
begin
  var Flat: string:= pMessage.Trim;
  if Length(Flat) > DLT_RESULT_MSG_MAX then
  begin
    var Detail: string:= Flat;
    if Length(Detail) > DLT_FAILURE_DETAIL_MAX then
      Detail:= Copy(Detail, 1, DLT_FAILURE_DETAIL_MAX - Length(CUT_NOTE)) + CUT_NOTE;
    AppendRaw(TPath.Combine(ExtractFileDir(FPath), 'failures.log'),
      '=== ' + DateToISO8601(Now, False) + TAB + FRunId + TAB + pName + CRLF + Detail + CRLF);
  end;
end;

procedure TDLResultsWriter.RunEnd(pTotal, pPass, pFail, pSkip: Integer; pMs: Int64; pExit: Integer);
begin
  AppendRaw(FPath, FormatLine(Now, FRunId, FExe, '-', 'RUN-END', '-', pMs,
    Format('total=%d pass=%d fail=%d skip=%d ms=%d exit=%d', [pTotal, pPass, pFail, pSkip, pMs, pExit])) + CRLF);
end;

end.
