unit DLT.T4e2.V156Lin1;

/// <summary>Twin of run_v156_LIN1.ps1 : LineageTests.exe over an engine index of a copy of tests\fixtures\v156\LIN1 (the B14 lineage facts); 7 checks -> 7 tests.</summary>
/// <remarks>Port of run_v156_LIN1.ps1 (DTEST4E slice 2): the build goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a later check after a failed fatal one is red with "not reached". Category t4e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_LIN1.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e2')]
  TDLT4e2V156Lin1Test = class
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
    procedure T4e2V156Lin1Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,

  DLT.T4e2.Common;

const
  CHECKS: array[0..7] of string = (
    'the engine exists', 'the test runner builds (gated dcc)', 'the test exe exists', 'the fixture index succeeds',
    'no SKIP line', 'a SUMMARY line (the test exe did not crash)', 'exit 0 and fail=0', 'the summary reports passes (pass>0)');

procedure Run(pSeq: TT4e2Seq; const pWork: string);
begin
  if not pSeq.Add(TDLPaths.EngineExe <> '', 'no engine', True) then
    Exit;
  var Exe: string:= TDLPaths.Repo('tests\fieldrepo\LineageTests.exe');
  if not TT4e2.Build(pSeq, 'build\_build_fieldrepo_lineage_tests_local.bat', [], '\[dcc\w*\] Error|: error | Fatal: ', Exe) then
    Exit;
  if not TT4e2.ExeThere(pSeq, Exe) then
    Exit;
  var Dir: string:= TPath.Combine(pWork, 'fx');
  TDirectory.Copy(TDLPaths.Repo('tests\fixtures\v156\LIN1'), Dir);
  var Db: string:= TPath.Combine(pWork, 'lin1.sqlite');
  var I: TDLProcResult:= TT4e2.Eng(['index', Dir, '--db', Db], pWork);
  if not pSeq.Add((I.ExitCode = 0) and TFile.Exists(Db), 'the fixture index failed: ' + I.StdOut, True) then
    Exit;
  var R: TDLProcResult:= TT4e2.RunExe(Exe, [Db, Dir], pWork);
  var Sum: string:= TT4e2.Verdict(pSeq, R, skNone, '', False, '^SUMMARY ');
  pSeq.Add(not TT4e2.Rx(Sum, 'pass=0\b'), 'summary: ' + Sum);
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e2v156lin1');
  var Seq: TT4e2Seq:= TT4e2Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e2V156Lin1Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e2V156Lin1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e2V156Lin1Test.T4e2V156Lin1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e2V156Lin1Check', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e2V156Lin1Test);

end.