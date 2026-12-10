unit DLT.T5as5.LookupConformance;

/// <summary>Twin of sdk\pascal\lookup\tests\run_lookup_conformance_selftest.ps1 (LK-IFACE, 1.63): the SDK lookup interface unit
/// equals the 1.62 golden byte for byte, and DLLookupLayerConformanceTests builds with dcc32 and dcc64 and exits 0 on both.</summary>
/// <remarks>The runner has no Check lines; its verdicts are the 5 tests: the byte compare, and per platform (Win32, Win64, its
/// default -Platforms) "build exits with BUILD_EXITCODE=0" and "the exe exits 0". COMPILES (S5 redesign 1): each platform is one
/// gated dcc (T5S5.Dcc: HOLD files and the 3-compiler machine cap are waited out, 30 min cap) with the runner's switches; -NU and
/// -E point into a TDLWorkDir folder (the runner's -Work). The runner's own "3+ dcc running -> FAIL" guard is replaced by the gate.
/// Category t5as5.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: DUnitX / FireDAC are not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit
  DLT.T2c4.Common;

type
  /// <summary>run_lookup_conformance_selftest.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as5')]
  TDLT5as5LookupConformanceTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Compares, builds both platforms (gated) and runs them once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per verdict of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure LookupConformanceCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T5as5.Common;

const
  NS = '"-NSSystem;Winapi;System.Win;Data;FireDAC;Vcl"';
  TAIL = 1500;

procedure TDLT5as5LookupConformanceTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var A: TBytes:= TFile.ReadAllBytes(TDLPaths.Repo('sdk\pascal\lookup\DLLookupLayerIntf.pas'));
  var B: TBytes:= TFile.ReadAllBytes(TDLPaths.Repo('tests\fieldrepo\fixtures\lookupsrc\tier3-interface\DLLookupLayerIntf.pas'));
  FRec.Add('interface unit equals the golden', (Length(A) = Length(B)) and ((Length(A) = 0) or CompareMem(@A[0], @B[0], Length(A))),
    Format('%d vs %d bytes', [Length(A), Length(B)]));
  var Work: string:= TDLWorkDir.New('t5as5lookup');
  try
    for var Plat: string in ['Win32', 'Win64'] do
    begin
      var Dcc: string:= (if Plat = 'Win32' then 'dcc32' else 'dcc64');
      var Out: string:= TPath.Combine(Work, Plat);
      var Bld: TDLProcResult:= T5S5.Dcc(TDLPaths.Repo('sdk\pascal\lookup\tests'), 'DLLookupLayerConformanceTests.dpr', Dcc, Out, NS);
      var Ok: Boolean:= Bld.Both.Contains('BUILD_EXITCODE=0');
      FRec.Add(Plat + ' build', Ok, Copy(Bld.Both, Length(Bld.Both) - TAIL, TAIL));
      if not Ok then
      begin
        FRec.Add(Plat + ' exit 0', False, 'not reached: the build failed');
        Continue;
      end;
      var R: TDLProcResult:= TDLProcess.Run(TPath.Combine(Out, 'bin\DLLookupLayerConformanceTests.exe'), [], Out);
      FRec.Add(Plat + ' exit 0', R.ExitCode = 0, Format('exit=%d %s', [R.ExitCode, Copy(R.Both, Length(R.Both) - TAIL, TAIL)]));
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT5as5LookupConformanceTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as5LookupConformanceTest.LookupConformanceCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('LookupConformanceCheck', ['interface unit equals the golden', 'Win32 build', 'Win32 exit 0', 'Win64 build', 'Win64 exit 0']);
  TDUnitX.RegisterTestFixture(TDLT5as5LookupConformanceTest);

end.
