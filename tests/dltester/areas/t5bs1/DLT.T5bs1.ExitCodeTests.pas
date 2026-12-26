unit DLT.T5bs1.ExitCodeTests;

/// <summary>Twin of tests\ergonomics\run_exitcode_tests.ps1: the --fail-on exit-code policy (ExitCodeFor: absent flag keeps the default, none, error, warning, info and an unknown severity) and the CLI contract that a run whose only findings were suppressed as OFF-by-default prints 0 finding(s) and exits 0, while --enable of that rule fires it and exits 1.</summary>
/// <remarks>15 runner checks -> 15 outcomes (11 policy checks that the runner got from a bare dcc64 build of ExitCodeTests.dpr, 4 CLI checks). The twin calls ExitCodeFor of the linked engine directly, so it needs no compiler and no build slot; the 4 CLI checks SPAWN the engine on tests\ergonomics\suppressed_only_fixture.pas (read in place, nothing written; stdout only like the runner's 2&gt;$null). Category t5bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_exitcode_tests.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs1')]
  TDLT5bs1ExitCodeTestsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Evaluates the policy table and runs the two CLI invocations once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ExitCodeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  DRagLint.Core.Model,
  DRagLint.Output.ExitCode,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common;

const
  IDS: array[0..14] of string = (
    'absent: default 1 preserved',
    'absent: default 0 preserved',
    'none: errors -> 0',
    'fail-on error: has error -> 1',
    'fail-on error: only warning -> 0',
    'fail-on warning: warning -> 1',
    'fail-on warning: only info -> 0',
    'fail-on info: info -> 1',
    'fail-on info: empty -> 0',
    'fail-on unknown: warning -> 1',
    'survivors-derived default: all-suppressed raw findings -> 0 (fixed contract)',
    'suppressed-only: bare run prints 0 finding(s)',
    'suppressed-only: bare run exits 0',
    'suppressed-only: --enable makes the rule fire',
    'suppressed-only: --enable run exits 1');

function Finding(const pSeverity: string): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.RuleId:= 'r';
  Result.Severity:= pSeverity;
end;

procedure TDLT5bs1ExitCodeTestsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Empty: TArray<TLintFinding>:= [];
  var Infos: TArray<TLintFinding>:= [Finding('info')];
  var Warns: TArray<TLintFinding>:= [Finding('info'), Finding('warning')];
  var Errs: TArray<TLintFinding>:= [Finding('warning'), Finding('error')];
  FRec.Add(IDS[0], ExitCodeFor(Warns, '', 1) = 1);
  FRec.Add(IDS[1], ExitCodeFor(Empty, '', 0) = 0);
  FRec.Add(IDS[2], ExitCodeFor(Errs, 'none', 1) = 0);
  FRec.Add(IDS[3], ExitCodeFor(Errs, 'error', 0) = 1);
  FRec.Add(IDS[4], ExitCodeFor(Warns, 'error', 0) = 0);
  FRec.Add(IDS[5], ExitCodeFor(Warns, 'warning', 0) = 1);
  FRec.Add(IDS[6], ExitCodeFor(Infos, 'warning', 0) = 0);
  FRec.Add(IDS[7], ExitCodeFor(Infos, 'info', 0) = 1);
  FRec.Add(IDS[8], ExitCodeFor(Empty, 'info', 0) = 0);
  FRec.Add(IDS[9], ExitCodeFor(Warns, 'typo', 0) = 1);
  FRec.Add(IDS[10], ExitCodeFor(Empty, '', IfThen(Length(Empty) > 0, 1, 0)) = 0);
  var Fx: TC4Fx:= TC4Fx.Create('t5bs1exitcode');
  try
    var Fixture: string:= TDLPaths.Repo('tests\ergonomics\suppressed_only_fixture.pas');
    TDLProcess.PlainDefaults:= True;  { the subject is a run without --enable }
    var Bare: TDLProcResult:= TT3.Go(Fx, ['lint', Fixture]);
    TDLProcess.PlainDefaults:= False;
    FRec.Add(IDS[11], Bare.StdOut.Contains('0 finding(s)'), Bare.StdOut);
    FRec.Add(IDS[12], Bare.ExitCode = 0, 'exit ' + IntToStr(Bare.ExitCode));
    var Enabled: TDLProcResult:= TT3.Go(Fx, ['lint', Fixture, '--enable', 'empty-argument-list']);
    FRec.Add(IDS[13], Enabled.StdOut.Contains('empty-argument-list'), Enabled.StdOut);
    FRec.Add(IDS[14], Enabled.ExitCode = 1, 'exit ' + IntToStr(Enabled.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs1ExitCodeTestsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs1ExitCodeTestsTest.T1ExitCodeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ExitCodeCheck', [IDS[0], IDS[1], IDS[2], IDS[3], IDS[4], IDS[5], IDS[6], IDS[7], IDS[8], IDS[9],
    IDS[10], IDS[11], IDS[12], IDS[13], IDS[14]]);
  TDUnitX.RegisterTestFixture(TDLT5bs1ExitCodeTestsTest);

end.
