unit DLT.T4e1.FieldrepoRegenVerify;

/// <summary>Twin of run_fieldrepo_regen_verify.ps1 : RegenVerifyTests.exe (regen-verify + spec 6.7 positive controls): SKIP only without Firebird, SUMMARY fail=0.</summary>
/// <remarks>Build-and-run runner -> TT4eExe (DLT.T4e.Dcc): the build goes through the machine-wide dcc gate (max 3 dcc, checkout mutex), a fresh repo exe is reused; one test per failure exit of the runner (build, exe, SKIP policy, summary line, exit 0 + fail=0). Category t4e1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fieldrepo_regen_verify.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e1')]
  TDLT4e1FieldrepoRegenVerifyTest = class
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
    procedure TT4e1FieldrepoRegenVerifyCheck(const pId: string);
  end;

implementation

uses
  DLT.T4e.Dcc;

function Spec: TT4eExeSpec;
begin
  var S: TT4eExeSpec;
  S:= TT4eExeSpec.Std('build\_build_fieldrepo_regenverify_tests_local.bat', 'tests\fieldrepo\regen\verify\RegenVerifyTests.exe');
  S.Fb:= True;
  S.Skip:= skFbLive;
  Result:= S;
end;

procedure TDLT4e1FieldrepoRegenVerifyTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  TT4eExe.Check(FRec, Spec, 't4e1fieldreporegenverify');
end;

procedure TDLT4e1FieldrepoRegenVerifyTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e1FieldrepoRegenVerifyTest.TT4e1FieldrepoRegenVerifyCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e1FieldrepoRegenVerifyCheck', TT4eExe.Ids(Spec.Verdict));
  TDUnitX.RegisterTestFixture(TDLT4e1FieldrepoRegenVerifyTest);

end.