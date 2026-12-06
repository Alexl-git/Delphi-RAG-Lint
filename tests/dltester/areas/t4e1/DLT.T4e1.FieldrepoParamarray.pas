unit DLT.T4e1.FieldrepoParamarray;

/// <summary>Twin of run_fieldrepo_paramarray.ps1 : ParamArrayTests.exe (Array-DML golden, plan diff, compile-gate apply): Summary fail=0.</summary>
/// <remarks>Build-and-run runner -> TT4eExe (DLT.T4e.Dcc): the build goes through the machine-wide dcc gate (max 3 dcc, checkout mutex), a fresh repo exe is reused; one test per failure exit of the runner (build, exe, SKIP policy, summary line, exit 0 + fail=0). Category t4e1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fieldrepo_paramarray.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e1')]
  TDLT4e1FieldrepoParamarrayTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds (gated) and runs the test exe once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per failure exit of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e1FieldrepoParamarrayCheck(const pId: string);
  end;

implementation

uses
  DLT.T4e.Dcc;

function Spec: TT4eExeSpec;
begin
  var S: TT4eExeSpec;
  S:= TT4eExeSpec.Std('build\_build_fieldrepo_paramarray_tests_local.bat', 'ParamArrayTests.exe');
  S.OutDirArg:= True;
  S.ErrorRx:= '\[dcc\w*\] Error|: error |Error: E\d+';
  S.Skip:= skIgnore;
  S.SummaryRx:= '^Summary: ';
  Result:= S;
end;

procedure TDLT4e1FieldrepoParamarrayTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  TT4eExe.Check(FRec, Spec, 't4e1fieldrepoparamarray');
end;

procedure TDLT4e1FieldrepoParamarrayTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e1FieldrepoParamarrayTest.TT4e1FieldrepoParamarrayCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e1FieldrepoParamarrayCheck', TT4eExe.Ids(Spec.Verdict));
  TDUnitX.RegisterTestFixture(TDLT4e1FieldrepoParamarrayTest);

end.