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
/// it prints the same text. Passes as SKIPPED without rsvars.bat. Category fix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_v167_AUTOFIX_FIX_dcc.ps1 twin: one test case per decline case.</summary>
  [TestFixture]
  [Category('fix')]
  TDLFixV167AutofixDccTest = class
  public
    /// <summary>Builds and runs the case before and after the fix; both runs must print pExpect.</summary>
    /// <param name="pRule">Rule id (folder under tests\autofix\declines).</param>
    /// <param name="pCase">Case unit base name.</param>
    /// <param name="pProg">Harness program base name under tests\fixtures\v167\AUTOFIXFIX.</param>
    /// <param name="pExpect">The program's non-blank output lines, trimmed, joined with '|'.</param>
    [Test]
    [TestCase('else-after-exit', 'else-after-exit,inlinevar,EaeInlineProg,in|released|after|1|2|0')]
    [TestCase('missing-const-param', 'missing-const-param,intfimpl,McpIntfProg,hello x|HELLO x')]
    [TestCase('method-could-be-static', 'method-could-be-static,dunitxattr,McsDunitxProg,tests=4 passed=4')]
    [TestCase('identical-then-else', 'identical-then-else,inlinevar,ItvInlineProg,in|released|after')]
    procedure BuildsAndBehaves(const pRule, pCase, pProg, pExpect: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.Fix.Common;

const
  DECLINES = 'tests\autofix\declines';
  HARNESS = 'tests\fixtures\v167\AUTOFIXFIX';
  MOVED_CASES = 'tests\fixtures\v167\AUTOFIXFIX\cases';
  RUN_TIMEOUT_MS = 60000;
  RSVARS_BAT = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@c738 -- REVIEWED 2026-12-04 v167 AUTOFIX-FIX: the installed Delphi rsvars.bat, as in DLT.Fix.Common and the twinned runner; the test passes as SKIPPED when it is absent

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

procedure TDLFixV167AutofixDccTest.BuildsAndBehaves(const pRule, pCase, pProg, pExpect: string);
begin
  if not TFile.Exists(RSVARS_BAT) then
  begin
    Assert.Pass('SKIP: no rsvars.bat');
    Exit;
  end;
  var Tag: string:= pRule + '/' + pCase;
  var Src: string:= TDLPaths.Repo(TPath.Combine(DECLINES, pRule));
  if not TFile.Exists(TPath.Combine(Src, pCase + '.pas')) then  // 1.67 INT: a case whose rule no longer fires moved beside the harness
    Src:= TDLPaths.Repo(TPath.Combine(MOVED_CASES, pRule));
  var Work: string:= TDLWorkDir.New('v167afx');
  try
    var UnitPath: string:= TPath.Combine(Work, pCase + '.pas');
    TFile.Copy(TPath.Combine(Src, pCase + '.pas'), UnitPath, True);
    TFile.Copy(TDLPaths.Repo(TPath.Combine(HARNESS, pProg + '.dpr')), TPath.Combine(Work, pProg + '.dpr'), True);
    var Extra: TArray<string>:= nil;
    var Cfg: string:= TPath.Combine(Src, pCase + '.config.json');
    if TFile.Exists(Cfg) then
      Extra:= ['--config', Cfg];
    var Out0: string;
    var Ok0: Boolean:= BuildAndRun(Work, pProg, Out0);
    Assert.IsTrue(Ok0 and (Out0 = pExpect),
      Tag + ': baseline builds and prints ''' + pExpect + ''' (harness positive control): ' + Out0);
    var Txt: string:= TDLEngine.Run(TFix.Args(['lint', '--file', UnitPath, '--fix', '--fix-rule', pRule, '--apply',
      '--no-backup'], Extra), Work).Both;
    var Out1: string;
    var Ok1: Boolean:= BuildAndRun(Work, pProg, Out1);
    Assert.IsTrue(Ok1, Tag + ': the bytes left by --fix --apply still build: ' + Out1 + ' ' + Txt.Trim);
    Assert.AreEqual(pExpect, Out1, Tag + ': ... and print the same text');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixV167AutofixDccTest);

end.