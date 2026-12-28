unit DLT.T4fs6.V152Hovercap;

/// <summary>Twin of run_v152_HOVERCAP.ps1 (lane HOVERCAP, 1.52, B51 remainder): the hover 'Init:' / 'Set by:' section and check-init stay inside their
/// wall-clock cap on the drag-lint project index, and an uncapped answer is unchanged. P0: every target resolves and has set_by; T1a/T1b: under
/// DRAGLINT_HOVER_SETBY_MAX_SECONDS=2 the solve's own clock and the wall clock minus the process baseline B0 stay within cap + margin; T2: at least
/// one capped hover timed out (the capped path was measured); T3/T3b: `check-init --max-seconds` is bounded and says it was stopped (T3b SKIPs a target whose uncapped answer finishes inside the cap); T4: a capped hover
/// keeps the complete writer list; V1a/V1b: uncapped check-init answers are not budget-limited and deterministic; U1: DRAGLINT_PROFILE hover prints
/// the used-in directions line; H1: the whole hover (profile total) stays within the 5 s hover cap + 200 ms (median of 3); C1-C3: in one `serve`
/// process the second check_init takes init orders and interface answers from the per-index-version cache and answers like a fresh CLI run.</summary>
/// <remarks>35 tests, 1:1 with the runner's Check lines (per target ids). The DB is a SCRATCH COPY (TT4fDb.ScratchCopy, one at a time) of the drag-lint
/// project index named by DLTESTER_HOVERCAP_DB, else the worktree's src\cli\_D-RAG\drag-lint.sqlite; the real file is only read for the copy and never
/// given to an engine. SKIP (Assert.Pass) when neither exists, as the sibling real-index twins. The -BaseExe comparison arm of V1b is twinned through DLTESTER_BASE_EXE
/// (the deterministic arm is). Category t4fs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_HOVERCAP.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs6')]
  TDLT4fs6V152HovercapTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V152HovercapCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.Generics.Collections,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common,
  DLT.T4fs6.Common;

const
  CAP_TARGETS: array[0..3] of string = (
    'DRagLint.Core.ControlChannel.GBeat', 'DRagLint.Core.LintBudget.GClock', 'DRagLint.Charts.Trace.Anchor.TTraceAnchorResolver.FIndex',
    'DRagLint.Storage.SQLite.TSQLiteSymbolStore.FConn');
  VERDICT_TARGETS: array[0..3] of string = (
    'DRagLint.Query.HappensBefore.Types.GHbTimedOut', 'DRagLint.Core.LintBudget.GClock', 'DRagLint.Charts.Trace.Anchor.TTraceAnchorResolver.FIndex',
    'DRagLint.Lint.SharedScope.GUnindexedPeerOf');
  T3_TARGETS: array[0..1] of string = ('DRagLint.Core.ControlChannel.GBeat', 'DRagLint.Storage.SQLite.TSQLiteSymbolStore.FConn');
  CAP_S = 2;
  MARGIN_S = 1;
  HOVER_CAP_S = 5;
  SLACK_MS = 200;
  RUNS = 3;
  UNCAPPED_S = 600;
  MS_PER_S = 1000;
  CALL_MS = 600_000;
  MCP_MS = 1_200_000;
  ID_T2 = 'T2 control: at least one capped hover was stopped by the cap (timed_out)';
  ID_U1 = 'U1 DRAGLINT_PROFILE hover prints the used-in directions line with >= 1 call';
  ID_C1 = 'C1 serve prints one CHECK-INIT PROFILE line per check_init';
  ID_C2 = 'C2 second check_init: init-orders and interface-answers come from the cache';
  ID_C3 = 'C3 the cached answer == a fresh process answer (minus ms)';
  FCONN = 'DRagLint.Storage.SQLite.TSQLiteSymbolStore.FConn';
  GCLOCK = 'DRagLint.Core.LintBudget.GClock';
  FINDEX = 'DRagLint.Charts.Trace.Anchor.TTraceAnchorResolver.FIndex';
  PROFILE_ENV = 'DRAGLINT_PROFILE';
  CAP_ENV = 'DRAGLINT_HOVER_SETBY_MAX_SECONDS';

function IdP0(const pQ: string): string;
begin
  Result:= 'P0 ' + pQ + ' resolves and has set_by';
end;

function IdT1a(const pQ: string): string;
begin
  Result:= Format('T1a hover %s: solve clock <= %d+%d s', [pQ, CAP_S, MARGIN_S]);
end;

function IdT1b(const pQ: string): string;
begin
  Result:= Format('T1b hover %s: wall - B0 <= %d+%d s', [pQ, CAP_S, MARGIN_S]);
end;

function IdT4(const pQ: string): string;
begin
  Result:= 'T4 capped hover ' + pQ + ' keeps every writer';
end;

function IdT3(const pQ: string): string;
begin
  Result:= Format('T3 check-init %s --max-seconds %d: budget.ms and wall - B0 <= %d+%d s', [pQ, CAP_S, CAP_S, MARGIN_S]);
end;

function IdT3b(const pQ: string): string;
begin
  Result:= 'T3b check-init ' + pQ + ' says it was stopped';
end;

function IdV1a(const pQ: string): string;
begin
  Result:= 'V1a ' + pQ + ' uncapped answer is not budget-limited';
end;

/// <summary>The runner's -BaseExe: the pre-lane engine to compare the uncapped answer with (env DLTESTER_BASE_EXE), '' when none is given or the file is absent.</summary>
function BaseExe: string;
begin
  Result:= GetEnvironmentVariable('DLTESTER_BASE_EXE');
  if (Result <> '') and not TFile.Exists(Result) then
    Result:= '';
end;

function IdV1b(const pQ: string): string;
begin
  Result:= 'V1b ' + pQ + (if BaseExe <> '' then ' uncapped answer == base engine''s' else ' uncapped answer is deterministic (no -BaseExe given)');
end;

function IdH1(const pQ: string): string;
begin
  Result:= Format('H1 hover %s: total (median of %d) <= %d s + %d ms', [pQ, RUNS, HOVER_CAP_S, SLACK_MS]);
end;

function AllIds: TArray<string>;
begin
  Result:= nil;
  for var Q: string in CAP_TARGETS do
    Result:= Result + [IdP0(Q), IdT1a(Q), IdT1b(Q)];
  Result:= Result + [IdT4(GCLOCK), IdT4(FINDEX), ID_T2];
  for var Q: string in T3_TARGETS do
    Result:= Result + [IdT3(Q), IdT3b(Q)];
  for var Q: string in VERDICT_TARGETS do
    Result:= Result + [IdV1a(Q), IdV1b(Q)];
  Result:= Result + [ID_U1];
  for var Q: string in CAP_TARGETS do
    Result:= Result + [IdH1(Q)];
  Result:= Result + [ID_C1, ID_C2, ID_C3];
end;

/// <summary>The runners' WithoutMs: every "ms":N replaced by "ms":0.</summary>
function WithoutMs(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '"ms":\d+', '"ms":0');
end;

/// <summary>The runners' WritersText: the compact JSON of the writers array, '[]' when absent or empty.</summary>
function WritersText(pObj: TJSONValue): string;
begin
  var A: TJSONValue:= (if pObj is TJSONObject then TJSONObject(pObj).GetValue<TJSONValue>('writers', nil) else nil);
  Result:= (if (A is TJSONArray) and (TJSONArray(A).Count > 0) then A.ToJSON else '[]');
end;

type
  /// <summary>The run state: the scratch DB copy and the measurements.</summary>
  TRun = class  // dl:ok high-response@faac -- REVIEWED 2026-12-08 DTEST4F: one static helper class per area, mirroring the runners helper functions; splitting it would scatter one fixture lifecycle
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FDb: string;
    FBase: Double;
    function Go(const pArgs: array of string; out pSecs: Double): TDLProcResult;
    function CheckInitRaw(const pQ: string; pSecs: Integer): string;
    procedure Timed(const pArgs: array of string; out pBest: Double; out pOut: string);
    { FRec is the recorder of the group while it runs. }
    procedure UnderLimit(const pName: string; const pGroup: TProc);
    procedure CappedHovers;
    procedure CappedCheckInit;
    procedure Verdicts;
    procedure Profile;
    procedure HoverTotals;
    procedure Cache;
  public
    constructor Create(pRec: TC4Rec; const pSource: string);
    destructor Destroy; override;
    procedure Go2;
  end;

constructor TRun.Create(pRec: TC4Rec; const pSource: string);
begin
  inherited Create;
  FRec:= pRec;
  FFx:= TC4Fx.Create('t4fs6hc');
  TDirectory.CreateDirectory(FFx.P('copy'));
  FDb:= TT4fDb.Guard(TT4fDb.ScratchCopy(pSource, FFx.P('copy')));
end;

destructor TRun.Destroy;
begin
  FFx.Free;
  inherited Destroy;
end;

function TRun.Go(const pArgs: array of string; out pSecs: Double): TDLProcResult;
begin
  var T0: UInt64:= GetTickCount64;
  Result:= TDLProcess.Run(TS2.Exe, pArgs, FFx.Work, CALL_MS);
  pSecs:= (GetTickCount64 - T0) / MS_PER_S;
end;

function TRun.CheckInitRaw(const pQ: string; pSecs: Integer): string;
begin
  var S: Double;
  Result:= Go(['check-init', pQ, '--db', FDb, '--json', '--max-seconds', IntToStr(pSecs)], S).StdOut;
end;

/// <summary>The runners' Timed: best (smallest wall clock) of two runs of the same call.</summary>
procedure TRun.Timed(const pArgs: array of string; out pBest: Double; out pOut: string);
begin
  pBest:= MaxDouble;
  pOut:= '';
  for var K: Integer:= 1 to 2 do
  begin
    var S: Double;
    var R: TDLProcResult:= Go(pArgs, S);
    if S < pBest then
    begin
      pBest:= S;
      pOut:= R.StdOut;
    end;
  end;
end;

procedure TRun.UnderLimit(const pName: string; const pGroup: TProc);
begin
  var Whole: TC4Rec:= FRec;
  try
    Whole.Timed(pName,
      procedure(pRec: TC4Rec)
      begin
        FRec:= pRec;
        pGroup();
      end);
  finally
    FRec:= Whole;
  end;
end;

procedure TRun.CappedHovers;
begin
  var Limit: Double:= CAP_S + MARGIN_S;
  var Any: Boolean:= False;
  for var Q: string in CAP_TARGETS do
  begin
    TS4.SetEnv(CAP_ENV, IntToStr(CAP_S));
    var Secs: Double;
    var Txt: string;
    try
      Timed(['hover', '--qname', Q, '--db', FDb, '--format', 'json'], Secs, Txt);
    finally
      TS4.SetEnv(CAP_ENV, '');
    end;
    var H: TJSONObject:= TS6.ObjIn(Txt);
    try
      var SetBy: TJSONValue:= (if H = nil then nil else H.GetValue('set_by'));
      FRec.Add(IdP0(Q), SetBy is TJSONObject);
      if SetBy is not TJSONObject then
      begin
        FRec.Add(IdT1a(Q), False, 'no set_by');
        FRec.Add(IdT1b(Q), False, 'no set_by');
        Continue;
      end;
      var TimedOut: Boolean:= SetBy.GetValue<Boolean>('budget.timed_out', False);
      if TimedOut then
        Any:= True;
      var Ms: Double:= SetBy.GetValue<Double>('budget.ms', 0);
      FRec.Add(IdT1a(Q), Ms <= Limit * MS_PER_S, Format('set-by ms %.0f, state %s, timed_out %s', [Ms, SetBy.GetValue<string>('state', ''), BoolToStr(TimedOut, True)], TFormatSettings.Invariant));
      FRec.Add(IdT1b(Q), Secs - FBase <= Limit, Format('wall %.2f s - B0 %.2f s', [Secs, FBase], TFormatSettings.Invariant));
      if (Q = GCLOCK) or (Q = FINDEX) then
      begin
        var Ci: TJSONObject:= TS6.ObjIn(CheckInitRaw(Q, UNCAPPED_S));
        try
          if TimedOut then
            FRec.Add(IdT4(Q), WritersText(SetBy) = WritersText(Ci), Format('capped %d vs uncapped %d', [TS6.ArrCount(SetBy, 'writers'), TS6.ArrCount(Ci, 'writers')]))
          else
            FRec.Add(IdT4(Q), True, 'SKIP: not stopped by the cap on this index');
        finally
          Ci.Free;
        end;
      end;
    finally
      H.Free;
    end;
  end;
  FRec.Add(ID_T2, Any);
end;

procedure TRun.CappedCheckInit;
begin
  var Limit: Double:= CAP_S + MARGIN_S;
  for var Q: string in T3_TARGETS do
  begin
    var Secs: Double;
    var Txt: string;
    Timed(['check-init', Q, '--db', FDb, '--json', '--max-seconds', IntToStr(CAP_S)], Secs, Txt);
    var J: TJSONObject:= TS6.ObjIn(Txt);
    try
      var Ms: Double:= (if J = nil then 0 else J.GetValue<Double>('budget.ms', 0));
      FRec.Add(IdT3(Q), (J <> nil) and (Ms <= Limit * MS_PER_S) and (Secs - FBase <= Limit), Format('ms %.0f, wall %.2f s', [Ms, Secs], TFormatSettings.Invariant));
      { v170 FIXDOC: whether the cap stops a target is a property of the index and the machine (FConn finished in
        1.8 s of a 2 s cap on the 1.70 tree, with the dab853ef0 engine as with the new one). When the UNCAPPED answer
        itself finishes inside the cap there is nothing to stop: SKIP, as T4 does. Otherwise the capped run must say
        it was stopped. T3 still bounds the capped run. }
      var Stopped: Boolean:= (J <> nil) and J.GetValue<Boolean>('budget.timed_out', False);
      var FullMs: Double:= -1;
      if not Stopped then
      begin
        var Full: TJSONObject:= TS6.ObjIn(CheckInitRaw(Q, UNCAPPED_S));
        try
          if (Full <> nil) and not Full.GetValue<Boolean>('budget.timed_out', False) then
            FullMs:= Full.GetValue<Double>('budget.ms', -1);
        finally
          Full.Free;
        end;
      end;
      if (not Stopped) and (FullMs >= 0) and (FullMs < CAP_S * MS_PER_S) then
        FRec.Add(IdT3b(Q), True, Format('SKIP: the uncapped answer finishes inside the cap on this index (%.0f ms)', [FullMs], TFormatSettings.Invariant))
      else
        FRec.Add(IdT3b(Q), Stopped and (J.GetValue<string>('verdict', '') <> 'SET'),
          Format('timed_out %s, uncapped ms %.0f', [BoolToStr(Stopped, True), FullMs], TFormatSettings.Invariant));
    finally
      J.Free;
    end;
  end;
end;

procedure TRun.Verdicts;
begin
  for var Q: string in VERDICT_TARGETS do
  begin
    var New_: string:= CheckInitRaw(Q, UNCAPPED_S);
    var Nj: TJSONObject:= TS6.ObjIn(New_);
    try
      FRec.Add(IdV1a(Q), (Nj <> nil) and not Nj.GetValue<Boolean>('budget.timed_out', False) and not Nj.GetValue<Boolean>('budget.exhausted', False),
        (if Nj = nil then 'no answer' else 'verdict ' + Nj.GetValue<string>('verdict', '')));
    finally
      Nj.Free;
    end;
    if BaseExe <> '' then
    begin
      var Old: TDLProcResult:= TDLProcess.Run(BaseExe, ['check-init', Q, '--db', FDb, '--json', '--max-seconds', IntToStr(UNCAPPED_S)], '', DLT_DEFAULT_TIMEOUT_MS);
      FRec.Add(IdV1b(Q), WithoutMs(New_) = WithoutMs(Old.StdOut));
    end
    else
    begin
      var Again: string:= CheckInitRaw(Q, UNCAPPED_S);
      FRec.Add(IdV1b(Q), WithoutMs(New_) = WithoutMs(Again));
    end;
  end;
end;

procedure TRun.Profile;
begin
  TS4.SetEnv(PROFILE_ENV, '1');
  var R: TDLProcResult;
  try
    var S: Double;
    R:= Go(['hover', '--qname', FCONN, '--db', FDb, '--format', 'md'], S);
  finally
    TS4.SetEnv(PROFILE_ENV, '');
  end;
  var M: TMatch:= TRegEx.Match(R.StdErr, 'used-in directions\s+([0-9.]+) s \((\d+) call\(s\)');
  FRec.Add(ID_U1, M.Success and (StrToInt(M.Groups[2].Value) >= 1), (if M.Success then M.Value else 'no line'));
end;

procedure TRun.HoverTotals;
begin
  for var Q: string in CAP_TARGETS do
  begin
    var Totals: TList<Double>:= TList<Double>.Create;
    try
      for var K: Integer:= 1 to RUNS do
      begin
        TS4.SetEnv(PROFILE_ENV, '1');
        TS4.SetEnv(CAP_ENV, IntToStr(HOVER_CAP_S));
        var R: TDLProcResult;
        try
          var S: Double;
          R:= Go(['hover', '--qname', Q, '--db', FDb, '--format', 'json'], S);
        finally
          TS4.SetEnv(PROFILE_ENV, '');
          TS4.SetEnv(CAP_ENV, '');
        end;
        var Mt: TMatch:= TRegEx.Match(R.StdErr, 'HOVER PROFILE .*?total (\d+) ms');
        if not Mt.Success then
          Mt:= TRegEx.Match(R.StdErr, 'HOVER PROFILE assemble (\d+) ms');
        if Mt.Success then
          Totals.Add(StrToInt(Mt.Groups[1].Value));
      end;
      Totals.Sort;
      var Med: Double:= (if Totals.Count = 0 then NaN else Totals[(Totals.Count - 1) div 2]);
      FRec.Add(IdH1(Q), (Totals.Count = RUNS) and (Med <= HOVER_CAP_S * MS_PER_S + SLACK_MS), Format('%d runs, median %.0f', [Totals.Count, Med], TFormatSettings.Invariant));
    finally
      Totals.Free;
    end;
  end;
end;

procedure TRun.Cache;
begin
  var First: string:= 'DRagLint.Query.HappensBefore.Types.GHbTimedOut';
  var Lines: TArray<string>:= ['{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}',
    Format('{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"check_init","arguments":{"target":"%s","max_seconds":%d}}}', [First, UNCAPPED_S]),
    Format('{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"check_init","arguments":{"target":"%s","max_seconds":%d}}}', [GCLOCK, UNCAPPED_S])];
  TS4.SetEnv(PROFILE_ENV, '1');
  var R: TT4fRpcResult;
  try
    R:= TT4fRpc.McpSession(TS2.Exe, FFx.Work, FDb, Lines, [], MCP_MS);
  finally
    TS4.SetEnv(PROFILE_ENV, '');
  end;
  try
    var Prof: TArray<string>:= nil;
    for var L: string in R.Proc.StdErr.Replace(#13#10, #10).Split([#10]) do
      if L.Contains('CHECK-INIT PROFILE') then
        Prof:= Prof + [L];
    FRec.Add(ID_C1, Length(Prof) = 2, Format('%d line(s)', [Length(Prof)]));
    var P2: string:= (if Length(Prof) >= 2 then Prof[1] else '');
    FRec.Add(ID_C2, TS6.Has(P2, 'init-orders \d+ ms \(cached\)') and TS6.Has(P2, 'interface-answers \d+ ms \(cached\)'), P2);
    var Mtxt: string:= '';
    var Res: TJSONValue:= R.ResultOf(3);  // dl:ok magic-literal@0e05 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var Content: TJSONArray:= (if Res is TJSONObject then TJSONObject(Res).GetValue<TJSONArray>('content', nil) else nil);
    if (Content <> nil) and (Content.Count > 0) then
      Mtxt:= Content.Items[0].GetValue<string>('text', '').Trim;
    var Ctxt: string:= CheckInitRaw(GCLOCK, UNCAPPED_S).Trim;
    FRec.Add(ID_C3, (Mtxt <> '') and (WithoutMs(Mtxt) = WithoutMs(Ctxt)), Format('mcp %d chars, cli %d chars', [Mtxt.Length, Ctxt.Length]));
  finally
    R.Free;
  end;
end;

procedure TRun.Go2;
begin
  TDLProcess.AtNormalPriority(
    procedure
    begin
      // warm-up, untimed: the first open of a fresh copy pays the file cache / on-access scan
      var S: Double;
      Go(['query', '--name', 'GBeat', '--db', FDb], S);
      var Txt: string;
      Timed(['query', '--name', 'GBeat', '--db', FDb], FBase, Txt);
      UnderLimit('hover cap', CappedHovers);
      UnderLimit('check-init cap', CappedCheckInit);
    end);
  Verdicts;
  Profile;
  TDLProcess.AtNormalPriority(
    procedure
    begin
      UnderLimit('hover totals', HoverTotals);
    end);
  Cache;
end;

procedure TDLT4fs6V152HovercapTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Src: string:= GetEnvironmentVariable('DLTESTER_HOVERCAP_DB');
  if Src = '' then
    Src:= TDLPaths.Repo('src\cli\_D-RAG\drag-lint.sqlite');
  if not TFile.Exists(Src) then
  begin
    FSkip:= 'no drag-lint project index (set DLTESTER_HOVERCAP_DB or build src\cli\_D-RAG\drag-lint.sqlite)';
    Exit;
  end;
  var Run: TRun:= TRun.Create(FRec, Src);
  try
    Run.Go2;
  finally
    Run.Free;
  end;
end;

procedure TDLT4fs6V152HovercapTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs6V152HovercapTest.T1V152HovercapCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass('SKIP: ' + FSkip)
  else
    FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1V152HovercapCheck', AllIds);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs6V152HovercapTest);

end.
