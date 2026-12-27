unit DLT.T4fs3.LspFullRulesGuard;

/// <summary>Twin of run_lsp_full_rules_guard.ps1 (C1): `lsp --full-rules` (opt-in) runs `lint --json` out-of-process and publishes that set (missing-inherited-ctor and code-after-exit that the subset lacks) plus a stderr cost line whose finding count equals the published count; without the flag the subset stays and no cost line appears; a clean unit publishes an empty array, a missing file does not kill the server, the server's --db list reaches the child (used-unit-not-resolvable), and the flag-OFF publish stdout is byte-identical to the recorded baseline fixture (tests\autotest\fixtures\lsp\c1-off-baseline.txt). The child-stub group (T1 / L1 / S1 / E1) compiles FullRulesChildStub.cs with the real csc.exe and substitutes it for the child (DRAGLINT_FULLRULES_CHILD_EXE): timeout and invalid-JSON fallback, a slow-but-working child, a superseded child, UTF-8 round trip, no orphan stub.</summary>
/// <remarks>All of the runner's checks (1:1). The stub group waits out the lint budget, a 12 s burn and a 30 s supersede burn (about 80 s of wall time, as the runner). The runner's opt-in -BaselineExe arm (byte-compare against a pre-change engine) runs when DRAGLINT_FULLRULES_BASELINE_EXE names an engine and SKIPs without it. The runner was listed as realdb-blocked by a keyword match: its library is a scratch library-Win64.sqlite it indexes from a one-unit fixture (DRAGLINT_CONTEXT_DEFAULTS names it). The runner's `lsp` calls carried no --db; the twin passes a scratch fixture DB (the fixtures stay unowned by it), spawned private engine. Category t4fs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_full_rules_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs3')]
  TDLT4fs3LspFullRulesGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the sessions once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per twinned Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspFullRulesCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Diagnostics,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4fs4.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  DirtySrc =
    'unit FxDirty;'#13#10#13#10'interface'#13#10#13#10'uses System.Classes;'#13#10'type'#13#10'  TA = class(TPersistent)'#13#10'    constructor Create;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'constructor TA.Create;'#13#10 +
    'begin'#13#10'  Writeln(1);'#13#10'end;'#13#10#13#10'procedure Go(const S: string);'#13#10'begin'#13#10'  Exit;'#13#10'  Writeln(S);'#13#10'end;'#13#10#13#10'end.'#13#10;
  CleanSrc =
    'unit FxClean;'#13#10#13#10'interface'#13#10#13#10'/// <summary>Answer.</summary>'#13#10'function Answer: Integer;'#13#10#13#10'implementation'#13#10#13#10'function Answer: Integer;'#13#10 +
    'begin'#13#10'  Result := 0;'#13#10'end;'#13#10#13#10'end.'#13#10;

type
  /// <summary>One `lsp` run: the raw stdout / stderr and the published codes (',code,code,').</summary>
  TRun = record
    Out: string;
    Err: string;
    Codes: string;
    /// <summary>Stub runs: the marker file the substitute child writes exists.</summary>
    Marker: Boolean;
    /// <summary>Stub runs: wall seconds of the whole lsp run.</summary>
    Seconds: Double;
  end;

/// <summary>pSaves didSave notifications for one URI.</summary>
function SaveFrames(const pUri: string; pSaves: Integer): string;
begin
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    for var I: Integer:= 1 to pSaves do
      Sb.Append(TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didSave', '{"textDocument":{"uri":' + TT4fRpc.JStr(pUri) + '}}')));
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

/// <summary>The runner's RunLsp: initialize, didSave pSaves times, shutdown, exit; `lsp --db pDb` plus pFlags, on the engine pExe.</summary>
function RunLspN(pFx: TC4Fx; const pExe, pPas, pDb: string; const pFlags: array of string; pSaves: Integer): TRun;
begin
  var Uri: string:= TT4fRpc.FileUri(pPas);
  var Stdin: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}')) +
    SaveFrames(Uri, pSaves) + TT4fRpc.Frame(TT4fRpc.Msg(99, 'shutdown', '{}')) +  // dl:ok large-magic-number@fe86 -- REVIEWED 2026-12-08 TA: JSON-RPC request id 99 of shutdown copied from the runner RunLsp
    TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}'));
  var Args: TArray<string>:= ['lsp'];
  if pDb <> '' then
    Args:= Args + ['--db', TT4fDb.Guard(pDb)];
  for var F: string in pFlags do
    Args:= Args + [F];
  var R: TT4fRpcResult:= TT4fRpc.Script(pExe, Args, Stdin, pFx.Work, True);
  try
    Result.Out:= R.Proc.StdOut;
    Result.Err:= R.Proc.StdErr;
    Result.Codes:= ',';
    for var M: TMatch in TRegEx.Matches(Result.Out, '"code":"([a-z0-9\-]+)"') do
      Result.Codes:= Result.Codes + M.Groups[1].Value + ',';
  finally
    R.Free;
  end;
end;

/// <summary>The runner's NormOff: per-run paths, the version, Content-Length and the capabilities object masked.</summary>
function NormOff(const pS, pWork: string): string;
begin
  Result:= pS.Replace(pWork, '<W>').Replace(pWork.Replace('\', '/'), '<W>');
  Result:= TRegEx.Replace(Result, '"version":"[^"]*"', '"version":"<V>"');
  Result:= TRegEx.Replace(Result, 'Content-Length: \d+', 'Content-Length: <N>');
  var K: Integer:= Result.IndexOf('"capabilities":{');
  if K >= 0 then
  begin
    var Start: Integer:= K + Length('"capabilities":');
    var Depth: Integer:= 0;
    var EndPos: Integer:= -1;
    for var I: Integer:= Start to Length(Result) - 1 do
    begin
      if Result[I + 1] = '{' then
        Inc(Depth)
      else if Result[I + 1] = '}' then
      begin
        Dec(Depth);
        if Depth = 0 then
        begin
          EndPos:= I;
          Break;
        end;
      end;
    end;
    if EndPos >= 0 then
      Result:= Result.Substring(0, Start) + '"<CAPS>"' + Result.Substring(EndPos + 1);
  end;
end;

const
  DEFAULT_BUDGET_S = 8;
  DEFAULT_REAP_S = 2;
  WINDOW_SLACK_S = 25;
  SLOW_EXTRA_S = 4;
  MS_PER_S = 1000;
  SUPERSEDE_LIMIT_S = 50;
  E_ACUTE = $E9;
  BASELINE_IDS: array[0..4] of string = ('flag OFF: publish stdout is byte-identical to the pre-change engine (-BaselineExe)',
    'baseline compare control: both outputs carry publishDiagnostics and capabilities', 'baseline compare control: the baseline output holds at least one finding',
    'flag OFF with findings: publish stdout is byte-identical to the pre-change engine (-BaselineExe)', 'baseline compare control: a one-byte mutation of a diagnostic is DETECTED (compare can fail)');

/// <summary>The runner's RunLsp with the default engine: one didSave.</summary>
function RunLsp(pFx: TC4Fx; const pPas, pDb: string; const pFlags: array of string): TRun;
begin
  Result:= RunLspN(pFx, TT3.Exe, pPas, pDb, pFlags, 1);
end;

/// <summary>The runner's RunStub / RunStubMode: `lsp --full-rules` with DRAGLINT_FULLRULES_CHILD_EXE = the compiled stub, the stub's mode, marker, JSON file and sleep set around the run.</summary>
function RunStub(pFx: TC4Fx; const pStubExe, pMode, pTag, pPas, pJsonFile, pSleepMs: string; pSaves: Integer): TRun;  // dl:ok too-many-parameters@e509 -- REVIEWED 2026-12-08 TA: RunStub mirrors the runner RunStubMode inputs (stub, mode, tag, file, json, sleep, saves); a record would only move the same eight values
begin
  var Marker: string:= pFx.P('stub\' + pTag + '.marker');
  SetEnvironmentVariable('DRAGLINT_FULLRULES_CHILD_EXE', PChar(pStubExe));
  SetEnvironmentVariable('STUB_MODE', PChar(pMode));
  SetEnvironmentVariable('STUB_MARKER', PChar(Marker));
  if pJsonFile <> '' then
    SetEnvironmentVariable('STUB_JSON_FILE', PChar(pJsonFile));
  if pSleepMs <> '' then
    SetEnvironmentVariable('STUB_SLEEP_MS', PChar(pSleepMs));
  var Sw: TStopwatch:= TStopwatch.StartNew;
  try
    Result:= RunLspN(pFx, TT3.Exe, pPas, '', ['--full-rules'], pSaves);
  finally
    Sw.Stop;
    for var N: string in ['DRAGLINT_FULLRULES_CHILD_EXE', 'STUB_MODE', 'STUB_MARKER', 'STUB_JSON_FILE', 'STUB_SLEEP_MS'] do
      SetEnvironmentVariable(PChar(N), nil);
  end;
  Result.Marker:= TFile.Exists(Marker);
  Result.Seconds:= Sw.Elapsed.TotalSeconds;
end;

/// <summary>The runner's csc.exe lookup: Framework64 first, then Framework.</summary>
function FindCsc: string;
begin
  Result:= '';
  for var Fw: string in ['Framework64', 'Framework'] do
  begin
    var Cand: string:= TPath.Combine(GetEnvironmentVariable('WINDIR'), 'Microsoft.NET\' + Fw + '\v4.0.30319\csc.exe');
    if (Result = '') and TFile.Exists(Cand) then
      Result:= Cand;
  end;
end;

/// <summary>The runner's `(\d+)` constant read from a source file; -1 when absent.</summary>
function ConstOf(const pRelPath, pName: string): Integer;
begin
  var Path: string:= TDLPaths.Repo(pRelPath);
  var Txt: string:= (if TFile.Exists(Path) then TFile.ReadAllText(Path) else '');
  var M: TMatch:= TRegEx.Match(Txt, pName + '\s*=\s*(\d+)');
  Result:= (if M.Success then StrToInt(M.Groups[1].Value) else -1);
end;

/// <summary>The runner's T1 / L1 / S1 / E1 group: a csc-compiled stub stands in for the lint child (timeout, invalid JSON, slow-but-working, superseded, UTF-8).</summary>
procedure StubGroup(pRec: TC4Rec; pFx: TC4Fx; const pDirty, pCli: string);
begin
  var StubDir: string:= pFx.P('stub');
  TDirectory.CreateDirectory(StubDir);
  var StubExe: string:= TPath.Combine(StubDir, 'FullRulesChildStub.exe');
  var Csc: string:= FindCsc;
  if Csc <> '' then
    TDLProcess.Run(Csc, ['/nologo', '/out:' + StubExe, TDLPaths.Repo('tests\autotest\fixtures\lsp\FullRulesChildStub.cs')], pFx.Work);
  var BudgetMs: Integer:= ConstOf('src\core\DRagLint.Core.LintBudget.pas', 'LINT_CHILD_TIMEOUT_MS');
  var ReapMs: Integer:= ConstOf('src\lsp\DRagLint.LSP.Server.pas', 'LSP_FULL_RULES_REAP_MS');
  pRec.Add('T1 the timeout budget constants were read (LintBudget.pas + Server.pas)', (BudgetMs >= 0) and (ReapMs >= 0), 'LintBudget.pas ; Server.pas');
  var BudgetS: Integer:= (if BudgetMs >= 0 then BudgetMs div MS_PER_S else DEFAULT_BUDGET_S);
  var ReapS: Integer:= (if ReapMs >= 0 then ReapMs div MS_PER_S else DEFAULT_REAP_S);
  var WinLo: Integer:= BudgetS - 1;
  var WinHi: Integer:= BudgetS + ReapS + WINDOW_SLACK_S;
  if not TFile.Exists(StubExe) then
  begin
    pRec.Add('T1 the stub child compiled (csc.exe found and FullRulesChildStub.cs built)', False, 'csc=' + Csc);
    Exit;
  end;
  var Arr: string:= pCli.Substring(pCli.IndexOf('['), pCli.LastIndexOf(']') - pCli.IndexOf('[') + 1);
  var EmitF: string:= TPath.Combine(StubDir, 'emit.json');
  TFile.WriteAllText(EmitF, Arr.Replace('missing-inherited-ctor', 'zz-stub-rule'), TEncoding.ASCII);
  var Probe: TRun:= RunStub(pFx, StubExe, 'emit', 'stub-emit', pDirty, EmitF, '', 1);
  if not Probe.Marker then
  begin
    pRec.Add('T1 engine honours DRAGLINT_FULLRULES_CHILD_EXE', False, 'the stub never ran');
    Exit;
  end;
  pRec.Add('T1 CONTROL: substitute child is used (synthetic rule id published)', Probe.Codes.Contains(',zz-stub-rule,'));
  pRec.Add('T1 CONTROL: the real rule id is not published when the stub answered', not Probe.Codes.Contains(',missing-inherited-ctor,'));
  var To_: TRun:= RunStub(pFx, StubExe, 'sleep', 'stub-sleep', pDirty, '', '', 1);
  pRec.Add('T1 timeout: the child ran', To_.Marker);
  pRec.Add('T1 timeout: server waited out the budget (>= budget-1 s), then gave up well before the 60 s stub sleep', (To_.Seconds >= WinLo) and (To_.Seconds < WinHi),
    Format('%.1f s, window %d..%d s from LINT_CHILD_TIMEOUT_MS', [To_.Seconds, WinLo, WinHi], TFormatSettings.Invariant));
  pRec.Add('T1 timeout: stderr reports the fallback to the subset', TRegEx.IsMatch(To_.Err, 'full-rules fallback to the subset'));
  pRec.Add('T1 timeout: a publishDiagnostics frame is still sent (subset)', TRegEx.IsMatch(To_.Out, '"diagnostics":\['));
  pRec.Add('T1 timeout: no full-rules-only rule id is published', not To_.Codes.Contains(',missing-inherited-ctor,') and not To_.Codes.Contains(',zz-stub-rule,'));
  pRec.Add('T1 timeout: the timed-out child was terminated (no orphan stub)', TS4.CountAt(StubExe) = 0);
  // 1.40 lsp lane: the child budget is a STALL budget (burnemit burns CPU past the whole budget, then answers: working, so it must live)
  var Sl: TRun:= RunStub(pFx, StubExe, 'burnemit', 'stub-slow', pDirty, EmitF, IntToStr((BudgetS + SLOW_EXTRA_S) * MS_PER_S), 1);
  pRec.Add('L1 slow-but-working child (CPU busy for budget+4 s): findings ARRIVE (not killed at the budget)', Sl.Codes.Contains(',zz-stub-rule,'), Format('%.1f s', [Sl.Seconds], TFormatSettings.Invariant));
  pRec.Add('L1 slow-but-working child: no fallback to the subset', not TRegEx.IsMatch(Sl.Err, 'full-rules fallback to the subset'));
  pRec.Add('L1 slow-but-working child: it really ran longer than the old wall-clock budget', Sl.Seconds > BudgetS, Format('%.1f s > %d s', [Sl.Seconds, BudgetS], TFormatSettings.Invariant));
  // supersede: the first save's child burns, a second save of the SAME file is already waiting -> the first is killed, the second answers at once
  var Sp: TRun:= RunStub(pFx, StubExe, 'burnemit', 'stub-supersede', pDirty, EmitF, '30000', 2);
  pRec.Add('S1 superseded child: stderr says the first save was superseded', TRegEx.IsMatch(Sp.Err, 'full-rules superseded'));
  pRec.Add('S1 superseded child: the newer save is not held for the first child (killed, not waited out)', Sp.Seconds < SUPERSEDE_LIMIT_S, Format('%.1f s < 50 s (two un-superseded 30 s burns take 60+ s)', [Sp.Seconds], TFormatSettings.Invariant));
  pRec.Add('S1 superseded child: the newer save''s findings are published', Sp.Codes.Contains(',zz-stub-rule,'));
  pRec.Add('S1 superseded child: no orphan stub', TS4.CountAt(StubExe) = 0);
  // encoding: the child is asked for UTF-8 and the stub answers a non-ASCII rule id only then
  var Utf8F: string:= TPath.Combine(StubDir, 'utf8.json');
  TFile.WriteAllText(Utf8F, Arr.Replace('missing-inherited-ctor', 'zz-stub-@@E@@'), TEncoding.ASCII);
  var U8: TRun:= RunStub(pFx, StubExe, 'emit', 'stub-utf8', pDirty, Utf8F, '', 1);
  pRec.Add('E1 non-ASCII finding text round-trips (child run with --output-encoding utf8)', TRegEx.IsMatch(U8.Out, 'zz-stub-(' + Char(E_ACUTE) + '|\\u00e9)', [roIgnoreCase]));
  pRec.Add('E1 CONTROL: without utf8 the stub would have answered ''?'' (the flag is what makes the difference)', not TRegEx.IsMatch(U8.Out, 'zz-stub-\?'));
  var Bj: TRun:= RunStub(pFx, StubExe, 'badjson', 'stub-badjson', pDirty, '', '', 1);
  pRec.Add('T1 invalid JSON: the child ran', Bj.Marker);
  pRec.Add('T1 invalid JSON: stderr reports the fallback to the subset', TRegEx.IsMatch(Bj.Err, 'full-rules fallback to the subset'));
  pRec.Add('T1 invalid JSON: a publishDiagnostics frame is still sent', TRegEx.IsMatch(Bj.Out, '"diagnostics":\['));
  pRec.Add('T1 invalid JSON: nothing from the bad child is published', not Bj.Codes.Contains(',missing-inherited-ctor,'));
  pRec.Add('T1 CONTROL: emit-mode run did NOT fall back (the fallback line is not unconditional)', not TRegEx.IsMatch(Probe.Err, 'full-rules fallback to the subset'));
end;

/// <summary>The runner's -BaselineExe arm (DRAGLINT_FULLRULES_BASELINE_EXE): the flag-OFF publish stdout against a pre-change engine, plus controls that the compare can fail.</summary>
procedure BaselineArm(pRec: TC4Rec; pFx: TC4Fx; const pDirty, pOffNorm: string);
begin
  var BaseExe: string:= GetEnvironmentVariable('DRAGLINT_FULLRULES_BASELINE_EXE');
  if (BaseExe = '') or not TFile.Exists(BaseExe) then
  begin
    for var Id: string in BASELINE_IDS do
      pRec.Add(Id, True, 'SKIP: no DRAGLINT_FULLRULES_BASELINE_EXE');
    Exit;
  end;
  var Base: TRun:= RunLspN(pFx, BaseExe, pDirty, '', [], 1);
  pRec.Add(BASELINE_IDS[0], NormOff(Base.Out, pFx.Work) = pOffNorm, 'len ' + IntToStr(Length(NormOff(Base.Out, pFx.Work))) + ' vs ' + IntToStr(Length(pOffNorm)));
  var SubF: string:= pFx.P('FxSub.pas');
  TFile.WriteAllText(SubF, 'unit FxSub;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'procedure Go;'#13#10'var'#13#10'  A: Integer;'#13#10'begin'#13#10'  try'#13#10'    A := 1;'#13#10 +
    '  except'#13#10'  end;'#13#10'  Writeln(A);'#13#10'end;'#13#10#13#10'end.'#13#10, TEncoding.ASCII);
  var OffU: TRun:= RunLspN(pFx, TT3.Exe, SubF, '', [], 1);
  var BaseU: TRun:= RunLspN(pFx, BaseExe, SubF, '', [], 1);
  var NU: string:= NormOff(OffU.Out, pFx.Work);
  var BU: string:= NormOff(BaseU.Out, pFx.Work);
  pRec.Add(BASELINE_IDS[1], OffU.Out.Contains('publishDiagnostics') and BaseU.Out.Contains('publishDiagnostics') and OffU.Out.Contains('capabilities') and BaseU.Out.Contains('capabilities'));
  pRec.Add(BASELINE_IDS[2], TRegEx.IsMatch(BaseU.Out, '"diagnostics":\[\s*\{'));
  pRec.Add(BASELINE_IDS[3], BU = NU, 'len ' + IntToStr(Length(BU)) + ' vs ' + IntToStr(Length(NU)));
  var Mm: TMatch:= TRegEx.Match(BaseU.Out, '("message":")(.)');
  var Mut: string:= BaseU.Out;
  if Mm.Success then
    Mut:= BaseU.Out.Substring(0, Mm.Groups[2].Index) + (if Mm.Groups[2].Value = 'Z' then 'Y' else 'Z') + BaseU.Out.Substring(Mm.Groups[2].Index + 1);
  pRec.Add(BASELINE_IDS[4], NormOff(Mut, pFx.Work) <> NU);
end;

procedure TDLT4fs3LspFullRulesGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs3-frules');
  try
    // a tiny private Win64 library the defaults file names: hover / notice text never depends on the user's real defaults
    Fx.Put('libsrc\FxLib.pas', 'unit FxLib;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
    var LibDb: string:= Fx.P('library-Win64.sqlite');
    TT4s1.Idx(Fx, Fx.P('libsrc'), LibDb);
    Fx.Put('context-defaults.json', '{"libraries":{"Win64":{"libraryDb":' + TT4fRpc.JStr(LibDb) + '}}}');
    SetEnvironmentVariable('DRAGLINT_CONTEXT_DEFAULTS', PChar(Fx.P('context-defaults.json')));
    try
      Fx.Put('drag-lint-lint.json', '{ "enabled": ["missing-inherited-ctor"] }');
      Fx.Put('FxDirty.pas', DirtySrc);
      Fx.Put('FxClean.pas', CleanSrc);
      var Dirty: string:= Fx.P('FxDirty.pas');
      var Clean: string:= Fx.P('FxClean.pas');
      // the scratch project DB: indexes a folder that holds neither fixture (so both stay unowned by it) and the I1 fixtures
      Fx.Put('dbsrc\FxBase.pas', 'unit FxBase;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TBase = class'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
      Fx.Put('dbsrc\FxUses.pas', 'unit FxUses;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'uses FxBase, NoSuchUnitAnywhere;'#13#10#13#10'end.'#13#10);
      var Db: string:= Fx.P('fx.sqlite');
      TT4s1.Idx(Fx, Fx.P('dbsrc'), Db);
      var UsesF: string:= Fx.P('dbsrc\FxUses.pas');
      var Cli: string:= TT3.Go(Fx, ['lint', Dirty, '--json', '--db', TT4fDb.Guard(Db)]).Both;
      FRec.Add('CONTROL: `lint --json` reports missing-inherited-ctor on the fixture', Cli.Contains('"missing-inherited-ctor"'));
      // the OFF run carries NO --db, as the runner and the recorded baseline: an explicit --db adds a context-defaults fallback notice frame to the stdout the baseline pins.
      // The engine has no manifest and the defaults file names the scratch library, so no real DB is reachable.
      var Off: TRun:= RunLsp(Fx, Dirty, '', []);
      FRec.Add('flag OFF: missing-inherited-ctor is NOT published (baseline shape)', not Off.Codes.Contains(',missing-inherited-ctor,'));
      FRec.Add('flag OFF: no full-rules cost line on stderr', not TRegEx.IsMatch(Off.Err, 'drag-lint lsp: full-rules .+ \d+ ms \d+ findings'));
      var On_: TRun:= RunLsp(Fx, Dirty, Db, ['--full-rules']);
      FRec.Add('flag ON: missing-inherited-ctor IS published', On_.Codes.Contains(',missing-inherited-ctor,'));
      FRec.Add('flag ON: code-after-exit IS published', On_.Codes.Contains(',code-after-exit,'));
      FRec.Add('flag ON: source is drag-lint (unowned)', On_.Out.Contains('"source":"drag-lint (unowned)"'));
      var M: TMatch:= TRegEx.Match(On_.Err, 'drag-lint lsp: full-rules (.+) (\d+) ms (\d+) findings');
      FRec.Add('flag ON: stderr carries the cost line with numeric ms and count', M.Success, '[' + M.Value + ']');
      FRec.Add('flag ON: reported finding count equals the published diagnostic count', M.Success and (StrToIntDef(M.Groups[3].Value, -1) = TRegEx.Matches(On_.Out.Substring(On_.Out.LastIndexOf('publishDiagnostics')), '"source":"drag-lint').Count));
      var Cl: TRun:= RunLsp(Fx, Clean, Db, ['--full-rules']);
      FRec.Add('flag ON, clean fixture: publishes an empty diagnostics array', Cl.Out.Contains('"diagnostics":[]'));
      var Mc: TMatch:= TRegEx.Match(Cl.Err, 'full-rules (.+) (\d+) ms (\d+) findings');
      FRec.Add('flag ON, clean fixture: cost line reports 0 findings', Mc.Success and (Mc.Groups[3].Value = '0'), '[' + Mc.Value + ']');
      var Gone: TRun:= RunLsp(Fx, Fx.P('Nope.pas'), Db, ['--full-rules']);
      FRec.Add('flag ON, missing file: server survives and publishes an empty set', Gone.Out.Contains('"diagnostics":[]'));
      // I1: the child must get the server's own --db list. The library index goes with it: without one the rule judges nothing (2.8)
      var CliNoDb: string:= TT3.Go(Fx, ['lint', UsesF, '--json']).Both;
      var CliDb: string:= TT3.Go(Fx, ['lint', UsesF, '--db', TT4fDb.Guard(Db), '--library-db', LibDb, '--json']).Both;
      FRec.Add('CONTROL: lint --json WITHOUT --db lacks used-unit-not-resolvable', not CliNoDb.Contains('"used-unit-not-resolvable"'));
      FRec.Add('CONTROL: lint --json WITH --db reports used-unit-not-resolvable', CliDb.Contains('"used-unit-not-resolvable"'));
      var DbOn: TRun:= RunLsp(Fx, UsesF, Db, ['--full-rules', '--db', LibDb]);
      FRec.Add('flag ON with --db: the DB-dependent finding used-unit-not-resolvable IS published', DbOn.Codes.Contains(',used-unit-not-resolvable,'));
      StubGroup(FRec, Fx, Dirty, Cli);
      // I2: the OFF-path byte identity against the recorded baseline
      var Rec: string:= TFile.ReadAllText(TDLPaths.Repo('tests\autotest\fixtures\lsp\c1-off-baseline.txt'), TEncoding.UTF8);
      var OffNorm: string:= NormOff(Off.Out, Fx.Work);
      FRec.Add('flag OFF: publish stdout is byte-identical to the recorded baseline fixture', OffNorm = Rec, 'len ' + IntToStr(Length(Rec)) + ' vs ' + IntToStr(Length(OffNorm)) +
        #13#10'rec=' + Rec.Substring(0, Rec.Length) + #13#10'off=' + OffNorm);
      FRec.Add('flag OFF: the recorded baseline is not vacuous (initialize result + publishDiagnostics)', Rec.Contains('publishDiagnostics') and Rec.Contains('capabilities'));
      BaselineArm(FRec, Fx, Dirty, OffNorm);
    finally
      SetEnvironmentVariable('DRAGLINT_CONTEXT_DEFAULTS', nil);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs3LspFullRulesGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs3LspFullRulesGuardTest.T1LspFullRulesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspFullRulesCheck', ['CONTROL: `lint --json` reports missing-inherited-ctor on the fixture', 'flag OFF: missing-inherited-ctor is NOT published (baseline shape)',
    'flag OFF: no full-rules cost line on stderr', 'flag ON: missing-inherited-ctor IS published', 'flag ON: code-after-exit IS published', 'flag ON: source is drag-lint (unowned)',
    'flag ON: stderr carries the cost line with numeric ms and count', 'flag ON: reported finding count equals the published diagnostic count',
    'flag ON, clean fixture: publishes an empty diagnostics array', 'flag ON, clean fixture: cost line reports 0 findings',
    'flag ON, missing file: server survives and publishes an empty set', 'CONTROL: lint --json WITHOUT --db lacks used-unit-not-resolvable',
    'CONTROL: lint --json WITH --db reports used-unit-not-resolvable', 'flag ON with --db: the DB-dependent finding used-unit-not-resolvable IS published',
    'flag OFF: publish stdout is byte-identical to the recorded baseline fixture', 'flag OFF: the recorded baseline is not vacuous (initialize result + publishDiagnostics)',
    'T1 the timeout budget constants were read (LintBudget.pas + Server.pas)', 'T1 CONTROL: substitute child is used (synthetic rule id published)',
    'T1 CONTROL: the real rule id is not published when the stub answered', 'T1 timeout: the child ran',
    'T1 timeout: server waited out the budget (>= budget-1 s), then gave up well before the 60 s stub sleep', 'T1 timeout: stderr reports the fallback to the subset',
    'T1 timeout: a publishDiagnostics frame is still sent (subset)', 'T1 timeout: no full-rules-only rule id is published', 'T1 timeout: the timed-out child was terminated (no orphan stub)',
    'L1 slow-but-working child (CPU busy for budget+4 s): findings ARRIVE (not killed at the budget)', 'L1 slow-but-working child: no fallback to the subset',
    'L1 slow-but-working child: it really ran longer than the old wall-clock budget', 'S1 superseded child: stderr says the first save was superseded',
    'S1 superseded child: the newer save is not held for the first child (killed, not waited out)', 'S1 superseded child: the newer save''s findings are published',
    'S1 superseded child: no orphan stub', 'E1 non-ASCII finding text round-trips (child run with --output-encoding utf8)',
    'E1 CONTROL: without utf8 the stub would have answered ''?'' (the flag is what makes the difference)', 'T1 invalid JSON: the child ran',
    'T1 invalid JSON: stderr reports the fallback to the subset', 'T1 invalid JSON: a publishDiagnostics frame is still sent', 'T1 invalid JSON: nothing from the bad child is published',
    'T1 CONTROL: emit-mode run did NOT fall back (the fallback line is not unconditional)',
    BASELINE_IDS[0], BASELINE_IDS[1], BASELINE_IDS[2], BASELINE_IDS[3], BASELINE_IDS[4]]);
  TDUnitX.RegisterTestFixture(TDLT4fs3LspFullRulesGuardTest);

end.
