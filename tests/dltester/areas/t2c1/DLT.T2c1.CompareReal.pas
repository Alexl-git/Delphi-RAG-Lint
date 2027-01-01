unit DLT.T2c1.CompareReal;

/// <summary>`drag-lint compare` against charts\src\Ask-Report.ps1 on the FROZEN fixture pair
/// tests\fixtures\compare-real: who-reads, feeds-from (unpaired SQL refusal, same reason and way out on both sides) and
/// crosses-boundary answered by Ask-Report and rerun by compare, then the AFTER half of the pair (one unit
/// replaced) refused while stale and diffed, with its known removed / added rows, once reindexed.</summary>
/// <remarks>Twin of tests\autotest\run_compare_real.ps1 (check-for-check: one test case per Check of the runner,
/// 23 in all, each keeping its own message and the same expectation). The scenario is stateful (index, ask, swap
/// one unit, reindex), so SetupFixture runs it once in order and records one named outcome per Check; a Check
/// whose step never ran has no outcome and FAILS ("outcome recorded"), so a missing pwsh or fixture cannot pass.
/// The fixture is copied to scratch and indexed into two PRIVATE DBs (Delphi + SQL scripts) built fresh, so
/// there is no SKIP path. DRAGLINT_ASK_REPORT is cleared (compare must reach the REAL script, as the runner
/// does) and DRAGLINT_CHARTS_DIR is pinned to the repo's charts\src (the engine then reads the same
/// report-pairs.json as Ask-Report, wherever the engine exe lives); both are restored in TearDownFixture.
/// DLTESTER_COMPARE_REAL_FIXTURE names another fixture root (the mutant control; the runner's -Fixture).
/// Ask-Report runs through pwsh with -Engine TDLPaths.EngineExe (PWSH-ALLOW.tsv SUBJECT row).
/// Category t2c1.</remarks>

interface

uses
  System.Generics.Collections,
  DLT.Engine,
  DLT.Process,
  DUnitX.TestFramework;

type
  /// <summary>run_compare_real.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c1')]
  TDLT2cCompareRealTest = class
  strict private
    FWork: string;
    FProj: string;
    FClone: string;
    FSqlClone: string;
    FAsk: string;
    FPwsh: string;
    FOld: string;
    FSavedAsk: string;
    FSavedCharts: string;
    FCbRoot: string;  // short output root of the crosses-boundary bundle, removed by the teardown
    FOk: TDictionary<string, Boolean>;
    FWhy: TDictionary<string, string>;
    procedure Rec(const pName: string; pOk: Boolean; const pWhy: string = '');
    function Ask(const pArgs: array of string): TDLProcResult;
    function Rerun(const pOld, pCommand: string): TDLRunResult;
    function IndexClient: TDLRunResult;
    procedure PhaseWhoReads;
    procedure PhaseFeedsFrom;
    procedure PhaseCrossesBoundary;
    procedure PhaseAfter;
  public
    /// <summary>Runs the whole scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Restores the environment and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One case per Check of the runner (23 of them): asserts the outcome the single ordered scenario recorded under that id.</summary>
    /// <param name="pId">The check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure CompareRealCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T2c4.Common,
  DLT.Paths,
  DLT.Temp,
  DLT.WorkDir;

const
  TARGET = 'Blueprint4.TfrmBlueprint4.FNoRecursion';
  FF_TARGET = 'frmCausFail.colREASON';
  CB_TARGET = 'Blueprint4.ViewModel.TBlueprint_ViewModel.SendDeltaOperation';
  ASK_ENV = 'DRAGLINT_ASK_REPORT';
  CHARTS_ENV = 'DRAGLINT_CHARTS_DIR';
  FIXTURE_ENV = 'DLTESTER_COMPARE_REAL_FIXTURE';
  EXIT_USAGE = 2;
  EXIT_STALE = 3;
  ASK_PREFIX = 'ask-report: ';

procedure TDLT2cCompareRealTest.Rec(const pName: string; pOk: Boolean; const pWhy: string);
begin
  FOk.AddOrSetValue(pName, pOk);
  FWhy.AddOrSetValue(pName, pWhy);
end;

function TDLT2cCompareRealTest.Ask(const pArgs: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['-NoProfile', '-File', FAsk];
  for var X: string in pArgs do
    A:= A + [X];
  A:= A + ['-AllowStale', '-Plain', '-Engine', TDLPaths.EngineExe];
  Result:= TDLProcess.Run(FPwsh, A, FWork);
end;

function TDLT2cCompareRealTest.Rerun(const pOld, pCommand: string): TDLRunResult;
begin
  Result:= TDLEngine.Run(['compare', '--old', pOld, '--command', pCommand, '--db', FClone], FWork);
end;

function TDLT2cCompareRealTest.IndexClient: TDLRunResult;
begin
  Result:= TDLEngine.Run(['index', '--project', FProj, '--db', FClone], FWork);
end;

procedure TDLT2cCompareRealTest.SetupFixture;
begin
  FOk:= TDictionary<string, Boolean>.Create;
  FWhy:= TDictionary<string, string>.Create;
  FSavedAsk:= GetEnvironmentVariable(ASK_ENV);
  FSavedCharts:= GetEnvironmentVariable(CHARTS_ENV);
  FWork:= TDLWorkDir.New('comparereal');
  var Fixture: string:= GetEnvironmentVariable(FIXTURE_ENV);
  if Fixture = '' then
    Fixture:= TDLPaths.Repo('tests\fixtures\compare-real');
  FAsk:= TDLPaths.Repo('charts\src\Ask-Report.ps1');
  FPwsh:= FileSearch('pwsh.exe', GetEnvironmentVariable('PATH'));
  var HasFixture: Boolean:= TFile.Exists(TPath.Combine(Fixture, 'src\CmpReal.dproj'));
  Rec('fixture', HasFixture, 'missing: ' + Fixture);
  Rec('ask-script', TFile.Exists(FAsk), 'missing: ' + FAsk);
  Rec('pwsh', FPwsh <> '', 'pwsh.exe not on PATH');
  if not (HasFixture and TFile.Exists(FAsk) and (FPwsh <> '')) then
    Exit;
  SetEnvironmentVariable(ASK_ENV, nil);  // the REAL script, not the stub
  SetEnvironmentVariable(CHARTS_ENV, PChar(TDLPaths.Repo('charts\src')));
  TDirectory.Copy(Fixture, TPath.Combine(FWork, 'fx'));
  FProj:= TPath.Combine(FWork, 'fx\src\CmpReal.dproj');
  FClone:= TPath.Combine(FWork, 'client.sqlite');
  FSqlClone:= TPath.Combine(FWork, 'sql.sqlite');
  var R: TDLRunResult:= IndexClient;
  Rec('index', (R.ExitCode = 0) and TFile.Exists(FClone), Format('exit=%d err=%s', [R.ExitCode, R.StdErr]));
  R:= TDLEngine.Run(['index', TPath.Combine(FWork, 'fx\sql'), '--db', FSqlClone], FWork);
  Rec('sql-index', (R.ExitCode = 0) and TFile.Exists(FSqlClone), Format('exit=%d err=%s', [R.ExitCode, R.StdErr]));
  PhaseWhoReads;
  PhaseFeedsFrom;
  PhaseCrossesBoundary;
  PhaseAfter;
end;

procedure TDLT2cCompareRealTest.PhaseWhoReads;
begin
  FOld:= TPath.Combine(FWork, 'old.txt');
  var A: TDLProcResult:= Ask(['-Question', 'who-reads', '-Target', TARGET, '-DbPath', FClone]);
  Rec('old', (A.ExitCode = 0) and A.StdOut.Contains('drag-lint report who-reads'), Format('exit=%d err=%s', [A.ExitCode, A.StdErr]));
  Rec('old-readers', TRegEx.IsMatch(A.StdOut, '(?m)^  TfrmBlueprint4\.Rebuild @Blueprint4\.pas:33 ')
    and TRegEx.IsMatch(A.StdOut, '(?m)^  TfrmBlueprint4\.Refresh @Blueprint4\.pas:26 '), A.StdOut);
  TFile.WriteAllText(FOld, A.StdOut, TUTF8Encoding.Create(False));
  var R: TDLRunResult:= Rerun(FOld, 'who-reads -Target ' + TARGET);
  Rec('same-exit', R.ExitCode = 0, Format('exit=%d out=%s', [R.ExitCode, R.Both]));
  Rec('same-result', TRegEx.IsMatch(R.StdOut, '(?m)^result: no differences'), R.Both);
end;

procedure TDLT2cCompareRealTest.PhaseFeedsFrom;
begin
  var OldFf: string:= TPath.Combine(FWork, 'old-ff.txt');
  var A: TDLProcResult:= Ask(['-Question', 'feeds-from', '-Target', FF_TARGET, '-DbPath', FClone, '-SqlDbPath', FSqlClone]);
  Rec('ff-old', (A.ExitCode = 0) and A.StdOut.Contains('drag-lint report feeds-from'), Format('exit=%d err=%s', [A.ExitCode, A.StdErr]));
  Rec('ff-old-binding', A.StdOut.Contains('frmCausFail.tvCausFail.colREASON.DataBinding.FieldName = ''REASON'' @CausFail.dfm:'), A.StdOut);
  TFile.WriteAllText(OldFf, A.StdOut, TUTF8Encoding.Create(False));
  var P: TDLProcResult:= Ask(['-Question', 'feeds-from', '-Target', FF_TARGET, '-DbPath', FClone]);
  var Msg: string:= '';
  for var L: string in P.Both.Replace(#13, '').Split([#10]) do
    if L.StartsWith(ASK_PREFIX) then
    begin
      Msg:= L.Substring(Length(ASK_PREFIX));
      Break;
    end;
  Rec('ff-ask-refuses', (P.ExitCode = EXIT_USAGE) and Msg.Contains('also reads the SQL-script index'), Format('exit=%d out=%s', [P.ExitCode, P.Both]));
  var R: TDLRunResult:= Rerun(OldFf, 'feeds-from -Target ' + FF_TARGET);
  Rec('ff-compare-exit', R.ExitCode = EXIT_USAGE, Format('exit=%d out=%s', [R.ExitCode, R.Both]));
  { the two answers send the reader to different files for the pair, so the texts are not equal }
  var Same: Boolean:= Msg <> '';
  for var Part: string in ['feeds-from also reads the SQL-script index', FClone, 'pass -SqlDbPath'] do
    Same:= Same and Msg.Contains(Part) and R.Both.Contains(Part);
  Rec('ff-same-refusal', Same and R.Both.Contains('the new run failed (exit 2): feeds-from'), 'ask-report: ' + Msg + ' compare: ' + R.Both);
end;

procedure TDLT2cCompareRealTest.PhaseCrossesBoundary;
begin
  var OldCb: string:= TPath.Combine(FWork, 'old-cb.txt');
  { The bundle of this routine is named twice over (folder and .dot, about 150 characters), and under the tester's own
    nested TEMP the path passes the 259 characters dot.exe can open. It goes under the TEMP the tester was started with. }
  FCbRoot:= TPath.Combine(TDLTemp.OriginalTemp, TDLWorkDir.UniqueTag);
  var A: TDLProcResult:= Ask(['-Question', 'crosses-boundary', '-Target', CB_TARGET, '-DbPath', FClone, '-OutRoot', FCbRoot]);
  var Hint: string:= if A.StdErr.Contains('dot.exe can open') then 'TEMP of the tester is too long, start it with a shorter one: ' + TDLTemp.OriginalTemp + ' -- ' else '';
  Rec('cb-old', (A.ExitCode = 0) and A.StdOut.Contains('drag-lint report crosses-boundary'), Hint + Format('exit=%d err=%s', [A.ExitCode, A.StdErr]));
  TFile.WriteAllText(OldCb, A.StdOut, TUTF8Encoding.Create(False));
  var R: TDLRunResult:= Rerun(OldCb, 'crosses-boundary -Target ' + CB_TARGET);
  // exit 0 or 1: a no-row answer names its bundle folder, and the rerun's bundle lives elsewhere
  Rec('cb-compare', (R.ExitCode in [0, 1]) and TRegEx.IsMatch(R.StdOut, '(?m)^result: '), Format('exit=%d out=%s', [R.ExitCode, R.Both]));
end;

procedure TDLT2cCompareRealTest.PhaseAfter;
begin
  TFile.Copy(TPath.Combine(FWork, 'fx\after\Blueprint4.pas'), TPath.Combine(FWork, 'fx\src\Blueprint4.pas'), True);
  var R: TDLRunResult:= Rerun(FOld, 'who-reads -Target ' + TARGET);
  Rec('stale-exit', (R.ExitCode = EXIT_STALE) and R.Both.Contains('stale-index'), Format('exit=%d out=%s', [R.ExitCode, R.Both]));
  var Idx: TDLRunResult:= IndexClient;
  Rec('after-index', Idx.ExitCode = 0, Format('exit=%d err=%s', [Idx.ExitCode, Idx.StdErr]));
  var D: TDLRunResult:= Rerun(FOld, 'who-reads -Target ' + TARGET);
  var O: string:= D.StdOut;
  Rec('after-exit', (D.ExitCode = 1) and TRegEx.IsMatch(O, '(?m)^result: differences found'), Format('exit=%d out=%s', [D.ExitCode, D.Both]));
  Rec('after-totals', TRegEx.IsMatch(O, '(?m)^= 2 unchanged, - 2 removed, \+ 2 added\r?$'), O);
  Rec('after-rebuild', TRegEx.IsMatch(O, '(?m)^-   TfrmBlueprint4\.Rebuild @Blueprint4\.pas:33 '), O);
  Rec('after-refresh', TRegEx.IsMatch(O, '(?m)^-   TfrmBlueprint4\.Refresh @Blueprint4\.pas:26 ')
    and TRegEx.IsMatch(O, '(?m)^\+   TfrmBlueprint4\.Refresh @Blueprint4\.pas:28 '), O);
  Rec('after-toggle', TRegEx.IsMatch(O, '(?m)^\+   TfrmBlueprint4\.Toggle @Blueprint4\.pas:45 -- 1 read site: 45:13'), O);
end;

procedure TDLT2cCompareRealTest.TearDownFixture;
begin
  SetEnvironmentVariable(ASK_ENV, (if FSavedAsk = '' then nil else PChar(FSavedAsk)));
  SetEnvironmentVariable(CHARTS_ENV, (if FSavedCharts = '' then nil else PChar(FSavedCharts)));
  FOk.Free;
  FWhy.Free;
  TDLWorkDir.Drop(FWork);
  TDLWorkDir.Drop(FCbRoot);
end;

procedure TDLT2cCompareRealTest.CompareRealCheck(const pId: string);
begin
  var Ok: Boolean;
  var Why: string;
  Assert.IsTrue(FOk.TryGetValue(pId, Ok) and FWhy.TryGetValue(pId, Why), 'outcome recorded: ' + pId);
  Assert.IsTrue(Ok, pId + ' -- ' + Why);
end;

initialization
  TC4Registry.Add('CompareRealCheck', [
    'fixture', 'ask-script', 'pwsh', 'index', 'sql-index', 'old', 'old-readers', 'same-exit', 'same-result', 'ff-old',
    'ff-old-binding', 'ff-ask-refuses', 'ff-compare-exit', 'ff-same-refusal', 'cb-old', 'cb-compare', 'stale-exit',
    'after-index', 'after-exit', 'after-totals', 'after-rebuild', 'after-refresh', 'after-toggle']);
  TDUnitX.RegisterTestFixture(TDLT2cCompareRealTest);

end.
