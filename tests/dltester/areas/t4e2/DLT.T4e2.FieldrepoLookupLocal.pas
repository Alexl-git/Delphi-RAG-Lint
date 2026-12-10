unit DLT.T4e2.FieldrepoLookupLocal;

/// <summary>Twin of run_fieldrepo_lookup_local.ps1 : LookupLocalTests.exe (tier 1 / 2 lookup generator) plus the five applied fixtures compiled (gated) and loaded, compared with expected-load.txt; 12 checks -> 12 tests.</summary>
/// <remarks>Port of run_fieldrepo_lookup_local.ps1 (DTEST4E slice 2): the build goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name), a later check after a failed fatal one is red with "not reached". Category t4e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fieldrepo_lookup_local.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e2')]
  TDLT4e2FieldrepoLookupLocalTest = class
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
    procedure T4e2FieldrepoLookupLocalCheck(const pId: string);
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
  CHECKS: array[0..11] of string = (
    'U0 the unit tests build', 'U1 unit tests',
    'C1 tier-not-set compiles', 'C2 tier-not-set loads', 'C1 tier2-table compiles', 'C2 tier2-table loads',
    'C1 tier2-query compiles', 'C2 tier2-query loads', 'C1 tier2-module-setting compiles', 'C2 tier2-module-setting loads',
    'C1 tier2-reuse compiles', 'C2 tier2-reuse loads');

procedure Run(pSeq: TT4e2Seq; const pWork: string);
begin
  var Fx: string:= TDLPaths.Repo('tests\fixtures\fieldrepo\lookupsrc');
  var Exe: string:= TPath.Combine(pWork, 'LookupLocalTests.exe');
  var B: TDLProcResult:= TT4eDcc.RunRepoBat(TDLPaths.Repo('build\_build_fieldrepo_lookuplocal_tests_local.bat'), [pWork]);
  if not pSeq.Add(TT4eDcc.BuildOk(B.Both, ['BUILD_EXITCODE=0'], '\[dcc\w*\] Error|: error |Error: E\d+'), 'BUILD FAILED ' + Copy(B.Both, Length(B.Both) - 1500, 1500), True) then  // dl:ok magic-literal@973e, large-magic-number@973e -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    Exit;
  if not TFile.Exists(Exe) then
  begin
    pSeq.Add(False, 'test exe not found: ' + Exe, True);
    Exit;
  end;
  var Applied: string:= TPath.Combine(pWork, 'applied');
  var U: TDLProcResult:= TT4e2.RunExe(Exe, [Fx, Applied], pWork);
  var Sum: string:= TT4e2.LastLine(U.StdOut, '^SUMMARY ');
  pSeq.Add((U.ExitCode = 0) and (Sum <> '') and TT4e2.Rx(Sum, 'fail=0\b'), 'exit=' + IntToStr(U.ExitCode) + ' summary=[' + Sum + ']');
  for var Name: string in ['tier-not-set', 'tier2-table', 'tier2-query', 'tier2-module-setting', 'tier2-reuse'] do
  begin
    var Dir: string:= TPath.Combine(Applied, Name);
    var F: TDLProcResult:= TT4eDcc.RunRepoBat(TDLPaths.Repo('build\_build_fieldrepo_lookuplocal_form_local.bat'), [Dir]);
    var Ok: Boolean:= TT4eDcc.BuildOk(F.Both, ['BUILD_EXITCODE=0'], '\[dcc\w*\] Error|: error |Error: E\d+');
    if not pSeq.Add(Ok, 'BUILD FAILED ' + Copy(F.Both, Length(F.Both) - 600, 600)) then  // dl:ok magic-literal@5db1, large-magic-number@5db1 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    begin
      pSeq.Add(False, 'not reached: the form did not compile');
      Continue;
    end;
    var Got: string:= TT4e2.RunExe(TPath.Combine(Dir, 'App.exe'), [], pWork).StdOut.Trim;
    var Want: string:= TFile.ReadAllText(TPath.Combine(TPath.Combine(Fx, Name), 'expected-load.txt')).Trim;
    pSeq.Add(Got = Want, 'got: ' + Got + ' want: ' + Want);
  end;
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e2lookuplocal');
  var Seq: TT4e2Seq:= TT4e2Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e2FieldrepoLookupLocalTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e2FieldrepoLookupLocalTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e2FieldrepoLookupLocalTest.T4e2FieldrepoLookupLocalCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e2FieldrepoLookupLocalCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e2FieldrepoLookupLocalTest);

end.