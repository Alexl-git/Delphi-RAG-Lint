unit DLT.T4e1.FieldrepoSchemafacts;

/// <summary>Twin of run_fieldrepo_schemafacts.ps1 : SchemaFactsTests.exe: only 'SKIP 3k' lines allowed, SUMMARY fail=0.</summary>
/// <remarks>Build-and-run runner -> TT4eExe (DLT.T4e.Dcc): the build goes through the machine-wide dcc gate (max 3 dcc, checkout mutex), a fresh repo exe is reused; one test per failure exit of the runner (build, exe, SKIP policy, summary line, exit 0 + fail=0). Category t4e1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fieldrepo_schemafacts.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e1')]
  TDLT4e1FieldrepoSchemafactsTest = class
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
    procedure TT4e1FieldrepoSchemafactsCheck(const pId: string);
  end;

implementation

uses
  DLT.T4e.Dcc;

function Spec: TT4eExeSpec;
begin
  var S: TT4eExeSpec;
  S:= TT4eExeSpec.Std('build\_build_fieldrepo_schemafacts_tests_local.bat', 'tests\fieldrepo\SchemaFactsTests.exe');
  S.Skip:= skAllowRx;
  S.AllowSkipRx:= '^SKIP 3k ';
  Result:= S;
end;

procedure TDLT4e1FieldrepoSchemafactsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  TT4eExe.Check(FRec, Spec, 't4e1fieldreposchemafacts');
end;

procedure TDLT4e1FieldrepoSchemafactsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e1FieldrepoSchemafactsTest.TT4e1FieldrepoSchemafactsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e1FieldrepoSchemafactsCheck', TT4eExe.Ids(Spec.Verdict));
  TDUnitX.RegisterTestFixture(TDLT4e1FieldrepoSchemafactsTest);

end.