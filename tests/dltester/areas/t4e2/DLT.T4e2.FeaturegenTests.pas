unit DLT.T4e2.FeaturegenTests;

/// <summary>Twin of run_featuregen_tests.ps1 : FeatureGenTests.exe (the featuregen test runner): build, exe, only the absent-plugin-index SKIP allowed, summary fail=0; 5 checks -> 5 tests.</summary>
/// <remarks>Port of run_featuregen_tests.ps1 (DTEST4E slice 2): the build goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a later check after a failed fatal one is red with "not reached". Category t4e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_featuregen_tests.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e2')]
  TDLT4e2FeaturegenTestsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once and records its checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4e2FeaturegenTestsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,

  DLT.T4e2.Common;

const
  CHECKS: array[0..4] of string = (
    'the test runner builds (gated dcc)', 'the test exe exists', 'no unexpected SKIP line',
    'a summary line (the runner did not crash)', 'exit 0 and fail=0');
  { this one program takes 150 s alone and up to 500 s beside other work: the tester's usual 600 s ended it on a loaded machine and read as a crash }
  RUN_LIMIT_MS = 1800000;

procedure Run(pSeq: TT4e2Seq; const pWork: string);
begin
  var Exe: string:= TDLPaths.Repo('src\tools\featuregen\tests\FeatureGenTests.exe');
  if not TT4e2.Build(pSeq, 'build\_build_featuregen_tests_local.bat', [], '\[dcc\w*\] Error|: error ', Exe) then
    Exit;
  if not TT4e2.ExeThere(pSeq, Exe) then
    Exit;
  var SavedEng: string:= GetEnvironmentVariable('FEATUREGEN_TEST_ENGINE');
  var R: TDLProcResult;
  try
    TT4e2.Env('FEATUREGEN_TEST_ENGINE', TDLPaths.EngineExe);
    R:= TT4e2.RunExe(Exe, [], pWork, RUN_LIMIT_MS);
  finally
    TT4e2.Env('FEATUREGEN_TEST_ENGINE', SavedEng);
  end;
  TT4e2.Verdict(pSeq, R, skAllowRx, '^SKIP \S+ no plugin index at ', False, '^SUMMARY ');
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e2featuregen');
  var Seq: TT4e2Seq:= TT4e2Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e2FeaturegenTestsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e2FeaturegenTestsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e2FeaturegenTestsTest.T4e2FeaturegenTestsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e2FeaturegenTestsCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e2FeaturegenTestsTest);

end.