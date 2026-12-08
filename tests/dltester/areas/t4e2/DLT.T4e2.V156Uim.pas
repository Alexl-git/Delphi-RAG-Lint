unit DLT.T4e2.V156Uim;

/// <summary>Twin of run_v156_UIM.ps1 : FieldUsageTests.exe (field-usage query) over a real index of tests\fixtures\v156\UIM and UIP made by the engine; unit part + indexed part, 10 checks -> 10 tests.</summary>
/// <remarks>Port of run_v156_UIM.ps1 (DTEST4E slice 2): the build goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a later check after a failed fatal one is red with "not reached". Category t4e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_UIM.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e2')]
  TDLT4e2V156UimTest = class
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
    procedure T4e2V156UimCheck(const pId: string);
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
  CHECKS: array[0..9] of string = (
    'the test runner builds (gated dcc)', 'the test exe exists', 'the engine exists', 'the UIM fixture indexes',
    'the real-index cases ran (PASS R1)', 'a SUMMARY line', 'exit 0 and fail=0',
    'the UIP fixture indexes (a DB is written)', 'a SUMMARY line from the indexed case', 'indexed case: exit 0 and fail=0');

procedure Run(pSeq: TT4e2Seq; const pWork: string);
begin
  var Out: string:= TPath.Combine(pWork, 'out');
  TDirectory.CreateDirectory(Out);
  var Exe: string:= TPath.Combine(Out, 'FieldUsageTests.exe');
  if not TT4e2.Build(pSeq, 'build\_build_fieldrepo_fieldusage_tests_local.bat', [Out], '\[dcc\w*\] Error|Error: E\d+', '') then
    Exit;
  if not TT4e2.ExeThere(pSeq, Exe) then
    Exit;
  if not pSeq.Add(TDLPaths.EngineExe <> '', 'engine not found', True) then
    Exit;
  var FxDb: string:= TPath.Combine(Out, 'uim-fixture.sqlite');
  var I: TDLProcResult:= TT4e2.Eng(['index', TDLPaths.Repo('tests\fixtures\v156\UIM'), '--db', FxDb], pWork);
  if not pSeq.Add((I.ExitCode = 0) and TFile.Exists(FxDb), 'the fixture did not index: ' + I.StdOut, True) then
    Exit;
  var R: TDLProcResult:= TT4e2.RunExe(Exe, [FxDb], pWork);
  pSeq.Add(TT4e2.CountLines(R.StdOut, '^PASS R1 ') > 0, 'the real-index cases did not run (no PASS R1)', True);
  var Sum: string:= TT4e2.LastLine(R.StdOut, '^SUMMARY ');
  pSeq.Add(Sum <> '', 'no SUMMARY line', True);
  pSeq.Add((R.ExitCode = 0) and TT4e2.Rx(Sum, 'fail=0\b'), Format('exit=%d summary=[%s]', [R.ExitCode, Sum]), True);
  var FxDb2: string:= TPath.Combine(Out, 'fx.sqlite');
  TT4e2.Eng(['index', TDLPaths.Repo('tests\fixtures\v156\UIP'), '--db', FxDb2], pWork);
  if not pSeq.Add(TFile.Exists(FxDb2), 'the engine wrote no fixture DB', True) then
    Exit;
  var R2: TDLProcResult:= TT4e2.RunExe(Exe, ['--db', FxDb2], pWork);
  var Sum2: string:= TT4e2.LastLine(R2.StdOut, '^SUMMARY ');
  pSeq.Add(Sum2 <> '', 'no SUMMARY line from the indexed case', True);
  pSeq.Add((R2.ExitCode = 0) and TT4e2.Rx(Sum2, 'fail=0\b'), Format('exit=%d summary=[%s]', [R2.ExitCode, Sum2]), True);
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e2v156uim');
  var Seq: TT4e2Seq:= TT4e2Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e2V156UimTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e2V156UimTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e2V156UimTest.T4e2V156UimCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e2V156UimCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e2V156UimTest);

end.