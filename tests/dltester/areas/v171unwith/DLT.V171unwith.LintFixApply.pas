unit DLT.V171unwith.LintFixApply;

/// <summary>`lint --fix` on with-statement, with --apply on a project that is really built: the `--fix-rule` route rewrites and
/// the project compiles; a rewrite that breaks the build is rolled back byte for byte and reported; the `--rule` spelling runs
/// that one rule only and writes the same text through the compile gate.</summary>
/// <remarks>Fixture tests\fixtures\refactor\unwith, copied per test. `--library-db none`: only the record targets are candidates,
/// so no library copy is needed. The broken rewrite comes from the engine's own seam DRAGLINT_UNWITH_TEST_SKIP_PREFIX. Every
/// compiling call holds one TT4eDcc slot. The --fix-rule route has no build opt-out, so the control of the rollback
/// test is the broken text itself: written by hand it differs from the original and does not build. Category v171unwith.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T4e7.Common;

type
  /// <summary>The written half of `lint --fix` for with-statement.</summary>
  [TestFixture]
  [Category('v171unwith')]
  TDLV171UnwithLintFixApplyTest = class
  strict private
    FFx: TT4e7Fx;
    FSavedHidden: string;
    function UnitPath: string;
    function ProjectPath: string;
    function LintFix(const pExtra: array of string): TDLProcResult;
    function Builds: Boolean;
    procedure ResetProject;
  public
    /// <summary>Copies and indexes the fixture project; skips the test when RAD Studio is missing.</summary>
    [Setup] procedure Setup;
    /// <summary>Clears the seam, restores the environment and deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>--fix-rule --apply: exit 0, the block is rewritten, the project builds.</summary>
    [Test] procedure ApplyRewritesAndProjectBuilds;
    /// <summary>--fix-rule --apply with a rewrite that does not compile: exit 1, compile-error reported, file byte-identical.</summary>
    [Test] procedure BrokenRewriteIsRolledBack;
    /// <summary>--rule with-statement reports that rule only; without --rule the same file reports others too.</summary>
    [Test] procedure RuleFlagReportsOnlyThatRule;
    /// <summary>--rule with-statement --fix: a dry run writes nothing; --apply writes the --fix-rule text through the gate.</summary>
    [Test] procedure RuleFlagFixWritesTheSameText;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DLT.Paths,
  DLT.T2c4.Common,
  DLT.T4e.Dcc;

const
  FIXTURE = 'tests\fixtures\refactor\unwith';
  SUB = 'uw';
  RULE = 'with-statement';
  ENV_HIDDEN = 'UW_HIDDEN';
  ENV_SEAM = 'DRAGLINT_UNWITH_TEST_SKIP_PREFIX';
  SEAM_NAME = 'Y';
  WITH_TEXT = 'with FPt do';
  NEW_TEXT = 'FPt.Y:= FPt.X + 1;';
  BROKEN_TEXT = 'Y:= FPt.X + 1;';

function SameBytes(const pLeft, pRight: TBytes): Boolean;
begin
  Result:= (Length(pLeft) = Length(pRight)) and CompareMem(Pointer(pLeft), Pointer(pRight), Length(pLeft));
end;

{ Findings of `lint --json` output: those of RULE in pOwn, all others in pOther. }
procedure CountRules(const pJson: string; out pOwn, pOther: Integer);
begin
  pOwn:= 0;
  pOther:= 0;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, 'lint --json printed no array: ' + pJson);
    for var Item: TJSONValue in TJSONArray(Doc) do
      if Item.GetValue<string>('rule', '') = RULE then
        Inc(pOwn)
      else
        Inc(pOther);
  finally
    Doc.Free;
  end;
end;

function TDLV171UnwithLintFixApplyTest.UnitPath: string;
begin
  Result:= FFx.P(SUB + '\UwCases.pas');
end;

function TDLV171UnwithLintFixApplyTest.ProjectPath: string;
begin
  Result:= FFx.P(SUB + '\UwDemo.dproj');
end;

{ A fresh copy of the fixture with its index. UW_HIDDEN is unset for the index and set for builds, as the fixture needs. }
procedure TDLV171UnwithLintFixApplyTest.ResetProject;
begin
  FFx.CopyFixture(FIXTURE, SUB);
  Winapi.Windows.SetEnvironmentVariable(ENV_HIDDEN, nil);
  var Ix: TC4Res:= FFx.IndexProj(ProjectPath, FFx.P('uw.sqlite'), ['--library-db', 'none']);
  Winapi.Windows.SetEnvironmentVariable(ENV_HIDDEN, 'hidden');
  Assert.AreEqual(0, Ix.Code, 'index of the fixture project');
end;

procedure TDLV171UnwithLintFixApplyTest.Setup;
begin
  FSavedHidden:= GetEnvironmentVariable(ENV_HIDDEN);
  FFx:= TT4e7Fx.Create('v171unwith');
  if not TT4eDcc.Available then
    Assert.Pass('SKIP: no rsvars.bat (' + T4E_RSVARS + ')');
  ResetProject;
end;

procedure TDLV171UnwithLintFixApplyTest.TearDown;
begin
  Winapi.Windows.SetEnvironmentVariable(ENV_SEAM, nil);
  if FSavedHidden = '' then
    Winapi.Windows.SetEnvironmentVariable(ENV_HIDDEN, nil)
  else
    Winapi.Windows.SetEnvironmentVariable(ENV_HIDDEN, PChar(FSavedHidden));
  FreeAndNil(FFx);
end;

function TDLV171UnwithLintFixApplyTest.LintFix(const pExtra: array of string): TDLProcResult;
begin
  var Args: TArray<string>:= ['lint', '--fix', '--in', UnitPath, '--db', FFx.P('uw.sqlite'), '--library-db', 'none',
    '--project', ProjectPath, '--rsvars', T4E_RSVARS];
  for var Arg: string in pExtra do
    Args:= Args + [Arg];
  Result:= TT4eDcc.GatedRun(TDLPaths.EngineExe, Args, FFx.Work);
end;

{ MsBuild's own exit code is that of its last echo: the marker line tells the truth. }
function TDLV171UnwithLintFixApplyTest.Builds: Boolean;
begin
  Result:= TT4eDcc.BuildOk(TT4eDcc.MsBuild(ProjectPath, 'Debug', 'Win64').Both, ['BUILD_EXITCODE=0'], 'error [EF]\d+');
end;

procedure TDLV171UnwithLintFixApplyTest.ApplyRewritesAndProjectBuilds;
begin
  Assert.Contains(TFile.ReadAllText(UnitPath), WITH_TEXT, 'control: the fixture holds the block');
  var Run: TDLProcResult:= LintFix(['--fix-rule', RULE, '--apply']);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.Contains(Run.Both, 'the project builds');
  var After: string:= TFile.ReadAllText(UnitPath);
  Assert.DoesNotContain(After, WITH_TEXT);
  Assert.Contains(After, NEW_TEXT);
  Assert.IsTrue(Builds, 'the rewritten project builds on its own');
end;

procedure TDLV171UnwithLintFixApplyTest.BrokenRewriteIsRolledBack;
begin
  var Before: TBytes:= TFile.ReadAllBytes(UnitPath);
  Winapi.Windows.SetEnvironmentVariable(ENV_SEAM, SEAM_NAME);
  var Run: TDLProcResult:= LintFix(['--fix-rule', RULE, '--apply']);
  Winapi.Windows.SetEnvironmentVariable(ENV_SEAM, nil);
  Assert.AreEqual(1, Run.ExitCode, Run.Both);
  Assert.Contains(Run.Both, 'refused compile-error');
  Assert.Contains(Run.Both, 'Undeclared identifier: ''' + SEAM_NAME + '''');
  Assert.Contains(Run.Both, 'rolled back');
  Assert.IsTrue(SameBytes(Before, TFile.ReadAllBytes(UnitPath)), 'the file is byte-identical');

  // Control: the same broken text left on disk is seen by both checks.
  Assert.AreEqual(0, LintFix(['--fix-rule', RULE, '--apply']).ExitCode, 'control: without the seam the rewrite is applied');
  TFile.WriteAllText(UnitPath, TFile.ReadAllText(UnitPath).Replace(NEW_TEXT, BROKEN_TEXT), TEncoding.ASCII);
  Assert.IsFalse(SameBytes(Before, TFile.ReadAllBytes(UnitPath)), 'control: a file not rolled back differs');
  Assert.IsFalse(Builds, 'control: the broken text does not build');
end;

procedure TDLV171UnwithLintFixApplyTest.RuleFlagReportsOnlyThatRule;
begin
  var Own, Other: Integer;
  var Base: TArray<string>:= ['lint', '--in', UnitPath, '--db', FFx.P('uw.sqlite'), '--library-db', 'none', '--json'];
  CountRules(TDLProcess.Run(TDLPaths.EngineExe, Base + ['--rule', RULE], FFx.Work).StdOut, Own, Other);
  Assert.IsTrue(Own > 0, 'the rule reports');
  Assert.AreEqual(0, Other, 'no other rule reports');
  CountRules(TDLProcess.Run(TDLPaths.EngineExe, Base, FFx.Work).StdOut, Own, Other);
  Assert.IsTrue(Other > 0, 'control: without --rule other rules report on this file');
end;

procedure TDLV171UnwithLintFixApplyTest.RuleFlagFixWritesTheSameText;
begin
  var Before: TBytes:= TFile.ReadAllBytes(UnitPath);
  var Dry: TDLProcResult:= LintFix(['--rule', RULE]);
  Assert.AreEqual(0, Dry.ExitCode, Dry.Both);
  Assert.Contains(Dry.Both, 'pass --apply to write');
  Assert.IsTrue(SameBytes(Before, TFile.ReadAllBytes(UnitPath)), 'a dry run writes nothing');

  var Run: TDLProcResult:= LintFix(['--rule', RULE, '--apply']);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.Contains(Run.Both, 'compile gate: build 2 (after the write): 0 error(s)');
  var ViaRule: TBytes:= TFile.ReadAllBytes(UnitPath);
  Assert.IsFalse(SameBytes(Before, ViaRule), 'the file was rewritten');

  ResetProject;
  Assert.IsTrue(SameBytes(Before, TFile.ReadAllBytes(UnitPath)), 'setup: a fresh copy');
  Assert.AreEqual(0, LintFix(['--fix-rule', RULE, '--apply']).ExitCode);
  Assert.IsTrue(SameBytes(ViaRule, TFile.ReadAllBytes(UnitPath)), '--rule and --fix-rule write the same text');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171UnwithLintFixApplyTest);

end.