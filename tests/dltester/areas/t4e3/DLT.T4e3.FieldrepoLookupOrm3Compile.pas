unit DLT.T4e3.FieldrepoLookupOrm3Compile;

/// <summary>Twin of run_fieldrepo_lookup_orm3_compile.ps1 : LookupOrm3Tests.exe (generator byte parity), then the generated client unit built and run through the fixture's DLLookupLayerTests, the generated server unit built through DLLookupCacheTests; 8 checks -> 8 tests.</summary>
/// <remarks>Port of the runner (PS24-04): every compile goes through the dcc gate (DLT.T4e.Dcc), each step of the runner is one test (id = the step), a check after a fatal red step ("Fail" in the runner) is red with "not reached". The ORM3 trees (C:\Projects\DB\ORM3) are read, never written; a missing tree or toolchain is a red check, never a skip (as in the runner). Category t4e3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fieldrepo_lookup_orm3_compile.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e3')]
  TDLT4e3FieldrepoLookupOrm3CompileTest = class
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
    procedure T4e3FieldrepoLookupOrm3CompileCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e3.Common,
  DLT.T4e3.Orm3Gen;

const
  CHECKS: array[0..8] of string = (
    'LookupOrm3Tests builds (gated dcc)',
    'LookupOrm3Tests prints a SUMMARY line',
    'LookupOrm3Tests SUMMARY fail=0 and exit 0',
    '--emit writes the generated client, client interface and server units',
    'the client test project builds on the generated client unit',
    'DLLookupLayerTests prints a summary line',
    'DLLookupLayerTests: 0 failed and exit 0 on the generated client unit',
    'the server test project builds on the generated server unit',
    'the generated server unit built a test exe');

procedure Run(pSeq: TT4e3Seq; const pWork: string);  // dl:ok too-many-exit-points@fd5a -- REVIEWED 2026-12-23 LINTSWEEP24: test runner routine: each Exit is a fatal prerequisite bail-out, as the runner returned after a failed check
begin
  var Bin: string:= TDLPaths.Repo('tests\fieldrepo\LookupOrm3Tests.exe');
  if not TT4e3.Build(pSeq, 'build\_build_fieldrepo_lookuporm3_tests_local.bat', [], '\[dcc\w*\] Error|: error ', '') then
    Exit;
  TT4e3Orm3.StageDlls(Bin);
  var U: TDLProcResult:= TT4e3.RunExe(Bin, [], pWork);
  var Sum: string:= TT4e3.LastLine(U.StdOut, '^SUMMARY ');
  if not pSeq.Add(Sum <> '', 'LookupOrm3Tests printed no SUMMARY line (crashed)', True) then
    Exit;
  if not pSeq.Add((U.ExitCode = 0) and TT4e3.Rx(Sum, 'fail=0\b'), Sum + ' exit=' + IntToStr(U.ExitCode) + ' ' + TT4e3.LastLine(U.StdOut, '^FAIL'), True) then
    Exit;
  TT4e3.RunExe(Bin, ['--emit', TPath.Combine(pWork, 'gen')], pWork);
  var Missing: string:= '';
  for var F: string in ['gen\CLIENT\uDLLookupLayer_ORM3_CLIENT.PAS', 'gen\CLIENT\DLLookupLayerIntf.pas', 'gen\SERVER\uDLLookupCache_SERVER.PAS'] do
    if not TFile.Exists(TPath.Combine(pWork, F)) then
      Missing:= Missing + ' ' + F;  // dl:ok concat-in-loop@dbb7 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: builds a short fixture or diagnostic string from a handful of items
  if not pSeq.Add(Missing = '', '--emit did not write:' + Missing, True) then
    Exit;
  var Sv: string:= TT4e3Orm3.Layout(pWork, True);
  var Cl: string:= TPath.Combine(pWork, 'CLIENT\Tests\DLLookupLayer');
  var B: TDLProcResult:= TT4e3Orm3.MsBuildWin64(Cl, 'DLLookupLayerTests.dproj');
  if not pSeq.Add(TT4e3Orm3.LogOk(B.Both), 'client build: ' + Copy(B.Both, Length(B.Both) - 1500, 1500), True) then  // dl:ok large-magic-number@7835 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: limit/size/code-page literal copied from the runner check, used once
    Exit;
  var C: TDLProcResult:= TT4e3.RunExe(TPath.Combine(Cl, 'Win64\Debug\EXE\DLLookupLayerTests.exe'), [], Cl);
  var CSum: string:= TT4e3.LastLine(C.StdOut, '^DLLookupLayerTests: ');
  if not pSeq.Add(CSum <> '', 'DLLookupLayerTests (generated client unit) printed no summary line', True) then
    Exit;
  if not pSeq.Add((C.ExitCode = 0) and CSum.Contains(' 0 failed'), 'client: [' + CSum + '] exit=' + IntToStr(C.ExitCode) + ' ' + TT4e3.LastLine(C.StdOut, '^FAIL'), True) then
    Exit;
  B:= TT4e3Orm3.MsBuildWin64(Sv, 'DLLookupCacheTests.dproj');
  if not pSeq.Add(TT4e3Orm3.LogOk(B.Both), 'server build: ' + Copy(B.Both, Length(B.Both) - 1500, 1500), True) then  // dl:ok large-magic-number@79a3 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: limit/size/code-page literal copied from the runner check, used once
    Exit;
  pSeq.Add(TFile.Exists(TPath.Combine(Sv, 'Win64\Debug\EXE\DLLookupCacheTests.exe')), 'the generated server unit built no test exe');
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e3lookuporm3compile');
  var Seq: TT4e3Seq:= TT4e3Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e3FieldrepoLookupOrm3CompileTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e3FieldrepoLookupOrm3CompileTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e3FieldrepoLookupOrm3CompileTest.T4e3FieldrepoLookupOrm3CompileCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e3FieldrepoLookupOrm3CompileCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e3FieldrepoLookupOrm3CompileTest);

end.
