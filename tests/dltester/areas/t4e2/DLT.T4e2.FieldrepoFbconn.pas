unit DLT.T4e2.FieldrepoFbconn;

/// <summary>Twin of run_fieldrepo_fbconn.ps1 : FbConnStringTests.exe (refused --connection keys + live Firebird 4 reader) against a scratch database made with a private embedded engine; 5 checks -> 5 tests.</summary>
/// <remarks>Port of run_fieldrepo_fbconn.ps1 (DTEST4E slice 2): the build goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a later check after a failed fatal one is red with "not reached". Category t4e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fieldrepo_fbconn.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e2')]
  TDLT4e2FieldrepoFbconnTest = class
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
    procedure T4e2FieldrepoFbconnCheck(const pId: string);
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
  CHECKS: array[0..4] of string = (
    'the test runner builds (gated dcc)', 'the test exe exists', 'the live part is not skipped although Firebird 4 is here',
    'a SUMMARY line (the runner did not crash)', 'exit 0 and fail=0');

procedure Run(pSeq: TT4e2Seq; const pWork: string);
begin
  var Exe: string:= TDLPaths.Repo('tests\fieldrepo\FbConnStringTests.exe');
  if not TT4e2.Build(pSeq, 'build\_build_fieldrepo_fbconn_tests_local.bat', [], '\[dcc\w*\] Error|: error ', Exe) then
    Exit;
  if not TT4e2.ExeThere(pSeq, Exe) then
    Exit;
  var Embed: string;
  var Conn: string:= TT4e2.FbScratch(pWork, Embed);
  var Saved: TArray<string>:= [GetEnvironmentVariable('FIREBIRD'), GetEnvironmentVariable('DL_TEST_FB_EMBED'),
    GetEnvironmentVariable('DL_TEST_FB_CONNECTION')];
  var R: TDLProcResult;
  try
    TT4e2.Env('FIREBIRD', Embed);
    TT4e2.Env('DL_TEST_FB_EMBED', Embed);
    TT4e2.Env('DL_TEST_FB_CONNECTION', Conn);
    R:= TT4e2.RunExe(Exe, [], pWork);
  finally
    TT4e2.Env('FIREBIRD', Saved[0]);
    TT4e2.Env('DL_TEST_FB_EMBED', Saved[1]);
    TT4e2.Env('DL_TEST_FB_CONNECTION', Saved[2]);
  end;
  var Skips: Integer:= TT4e2.CountLines(R.StdOut, '^SKIP');
  pSeq.Add(not ((Skips > 0) and (Conn <> '')), 'the live part was skipped although Firebird 4 is here', True);
  var Sum: string:= TT4e2.LastLine(R.StdOut, '^SUMMARY ');
  pSeq.Add(Sum <> '', 'no SUMMARY line (the runner crashed)', True);
  pSeq.Add((R.ExitCode = 0) and TT4e2.Rx(Sum, 'fail=0\b'), Format('exit=%d summary=[%s]', [R.ExitCode, Sum]));
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e2fbconn');
  var Seq: TT4e2Seq:= TT4e2Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e2FieldrepoFbconnTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e2FieldrepoFbconnTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e2FieldrepoFbconnTest.T4e2FieldrepoFbconnCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e2FieldrepoFbconnCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e2FieldrepoFbconnTest);

end.