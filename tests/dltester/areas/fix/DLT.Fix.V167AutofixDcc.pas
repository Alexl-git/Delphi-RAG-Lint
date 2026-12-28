unit DLT.Fix.V167AutofixDcc;

/// <summary>Twin of tests\autotest\run_v167_AUTOFIX_FIX_dcc.ps1 (lane v167 AUTOFIX-FIX): three autofixes that wrote
/// wrong code. The fix is applied to a scratch copy of its decline case and the bytes left behind are BUILT AND RUN
/// with dcc64 -- a dry run proves the plan, never the bytes.</summary>
/// <remarks>Cases (unit from tests\autofix\declines\&lt;rule&gt;, harness program from tests\fixtures\v167\AUTOFIXFIX):
/// else-after-exit/inlinevar (unwrapped, an inline managed variable outlives the else block: the output order
/// changes), missing-const-param/intfimpl (const on an interface implementation: E2211), method-could-be-static/
/// dunitxattr (DUnitX [Test] / [TestCase] methods; a guard: DUnitX of Delphi 13 runs them static or not),
/// identical-then-else/inlinevar (the single-statement fallback unwrapped a block declaring an inline managed
/// variable: the output order changes). Per case, in the runner's order: the unfixed
/// program builds and prints the expected text (harness positive control); after `lint --fix --apply` it still builds;
/// it prints the same text. The runner's 12 checks = 12 tests, 1:1 (3 per case; 1.70 TESTCONVCF split the former 4 per-case
/// tests, which held the same three assertions each). Passes as SKIPPED without rsvars.bat. Category fix.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_AUTOFIX_FIX_dcc.ps1 twin: one test per Check of the runner.</summary>
  [TestFixture]
  [Category('fix')]
  TDLFixV167AutofixDccTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Builds and runs the four cases before and after the fix once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure FixAfxDcc_Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.Fix.Common;

type
  /// <summary>One decline case: rule folder, unit, harness program and the expected output.</summary>
  TAfxCase = record
    Rule: string;
    Case_: string;
    Prog: string;
    Expect: string;
  end;

const
  DECLINES = 'tests\autofix\declines';
  HARNESS = 'tests\fixtures\v167\AUTOFIXFIX';
  MOVED_CASES = 'tests\fixtures\v167\AUTOFIXFIX\cases';
  RUN_TIMEOUT_MS = 60000;
  RSVARS_BAT = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@c738 -- REVIEWED 2026-12-04 v167 AUTOFIX-FIX: the installed Delphi rsvars.bat, as in DLT.Fix.Common and

function Cases: TArray<TAfxCase>;
  function C(const pRule, pCase, pProg, pExpect: string): TAfxCase;
  begin
    Result.Rule:= pRule;
    Result.Case_:= pCase;
    Result.Prog:= pProg;
    Result.Expect:= pExpect;
  end;
begin
  Result:= [C('else-after-exit', 'inlinevar', 'EaeInlineProg', 'in|released|after|1|2|0'),
    C('missing-const-param', 'intfimpl', 'McpIntfProg', 'hello x|HELLO x'),
    C('method-could-be-static', 'dunitxattr', 'McsDunitxProg', 'tests=4 passed=4'),
    C('identical-then-else', 'inlinevar', 'ItvInlineProg', 'in|released|after')];
end;

function IdBase(const pCase: TAfxCase): string;
begin
  Result:= pCase.Rule + '/' + pCase.Case_;
end;

function IdBaseline(const pCase: TAfxCase): string;
begin
  Result:= IdBase(pCase) + ': baseline builds and prints ''' + pCase.Expect + ''' (harness positive control)';
end;

function IdBuilds(const pCase: TAfxCase): string;
begin
  Result:= IdBase(pCase) + ': the bytes left by --fix --apply still build';
end;

function IdSame(const pCase: TAfxCase): string;
begin
  Result:= IdBase(pCase) + ': ... and print the same ''' + pCase.Expect + '''';
end;

function Ids: TArray<string>;
begin
  Result:= nil;
  for var C: TAfxCase in Cases do
    Result:= Result + [IdBaseline(C), IdBuilds(C), IdSame(C)];
end;

/// <summary>Builds pProg.dpr in pDir with dcc64 and runs the exe.</summary>
/// <param name="pDir">Folder holding the program and its unit.</param>
/// <param name="pProg">Program base name.</param>
/// <param name="pOut">The output lines joined with '|' on success, the compiler errors otherwise.</param>
/// <returns>True when the program built and ran.</returns>
function BuildAndRun(const pDir, pProg: string; out pOut: string): Boolean;
begin
  pOut:= '';
  var Detail: string;
  var Exe: string:= TPath.Combine(pDir, pProg + '.exe');
  if (not TFix.Compiles(pDir, pProg + '.dpr', '-B -Q -U"' + pDir + '"', Detail)) or (not TFile.Exists(Exe)) then
  begin
    pOut:= Detail;
    Exit(False);
  end;
  var R: TDLProcResult:= TDLProcess.Run(Exe, [], pDir, RUN_TIMEOUT_MS);
  TFile.Delete(Exe);  { the next build must produce its own exe: a stale one cannot hide a failed compile }
  for var L: string in R.StdOut.Split([#10]) do
    if L.Trim <> '' then
      pOut:= pOut + (if pOut = '' then '' else '|') + L.Trim;
  Result:= True;
end;

/// <summary>Builds and runs one case before and after the fix and records its three checks.</summary>
/// <param name="pRec">The recorder.</param>
/// <param name="pCase">The case.</param>
procedure RunCase(pRec: TC4Rec; const pCase: TAfxCase);
begin
  var Src: string:= TDLPaths.Repo(TPath.Combine(DECLINES, pCase.Rule));
  var Fires: Boolean:= TFile.Exists(TPath.Combine(Src, pCase.Case_ + '.pas'));
  if not Fires then  // 1.67 INT: a case whose rule no longer fires moved beside the harness
    Src:= TDLPaths.Repo(TPath.Combine(MOVED_CASES, pCase.Rule));
  var Work: string:= TDLWorkDir.New('v167afx');
  try
    var UnitPath: string:= TPath.Combine(Work, pCase.Case_ + '.pas');
    TFile.Copy(TPath.Combine(Src, pCase.Case_ + '.pas'), UnitPath, True);
    TFile.Copy(TDLPaths.Repo(TPath.Combine(HARNESS, pCase.Prog + '.dpr')), TPath.Combine(Work, pCase.Prog + '.dpr'), True);
    var Extra: TArray<string>:= nil;
    var Cfg: string:= TPath.Combine(Src, pCase.Case_ + '.config.json');
    if TFile.Exists(Cfg) then
      Extra:= ['--config', Cfg];
    var Out0: string;
    var Ok0: Boolean:= BuildAndRun(Work, pCase.Prog, Out0);
    pRec.Add(IdBaseline(pCase), Ok0 and (Out0 = pCase.Expect), Out0);
    var Txt: string:= TDLEngine.Run(TFix.Args(['lint', '--file', UnitPath, '--fix', '--fix-rule', pCase.Rule, '--apply',
      '--no-backup'], Extra), Work).Both;
    { An engine that does nothing leaves bytes that build, too: it must say that it judged the unit, and where the rule still fires, that it had a finding. }
    var Judged: TMatch:= TRegEx.Match(Txt, 'autofix: no fixable findings \(of (\d+) finding\(s\)\)|fix: [1-9]\d* certain \(applied\)');
    var Ran: Boolean:= Judged.Success and not (Fires and (Judged.Groups.Count > 1) and (Judged.Groups[1].Value = '0'));
    var Out1: string;
    var Ok1: Boolean:= BuildAndRun(Work, pCase.Prog, Out1);
    pRec.Add(IdBuilds(pCase), Ok1 and Ran, Out1 + ' ' + Txt.Trim);
    pRec.Add(IdSame(pCase), Out1 = pCase.Expect, 'expected ' + pCase.Expect + ' got ' + Out1);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLFixV167AutofixDccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  if not TFile.Exists(RSVARS_BAT) then
  begin
    FSkip:= 'no rsvars.bat';
    Exit;
  end;
  for var C: TAfxCase in Cases do
    RunCase(FRec, C);
end;

procedure TDLFixV167AutofixDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLFixV167AutofixDccTest.FixAfxDcc_Check(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass('SKIP: ' + FSkip)
  else
    FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('FixAfxDcc_Check', Ids);
  TDUnitX.RegisterTestFixture(TDLFixV167AutofixDccTest);

end.
