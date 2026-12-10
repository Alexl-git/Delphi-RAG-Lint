unit DLT.T4fs18.V1511NamingAccessors;

/// <summary>Twin of run_v1511_NAMING_accessors.ps1: the lane NAMING (1.51.1) guard -- field-name-prefix accepts a lowercase "f" prefix (R1); method-pascalcase exempts Get/Set accessors named after a DB column and every method of a *_TLB.pas unit (R4); each of the three tests\lint fixture families runs through the lint fixture harness and must come back with exit 0.</summary>
/// <remarks>Twin of run_v1511_NAMING_accessors.ps1, check for check: the runner calls tests\lint\run_lint_tests.ps1 once per filter; the twin runs the same harness logic (DLT.T4fs18.H2Common LintFixtures: a spawned private-engine `lint` per matching fixture with a staged copy of repo rules\ as --rules-dir) once per filter and asserts the harness exit code 0 (PASS) per filter. Category T4fs18.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_NAMING_accessors.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs18')]
  TDLT4fs18NamingAccessorsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the three filters once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per filter of the runner.</summary>
    /// <param name="pId">The filter, as the runner prints it after PASS.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S18NamingAccessorsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4fs18.H2Common;

procedure TDLT4fs18NamingAccessorsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  for var Flt: string in ['field-name-prefix-lowercase-f*', 'method-pascalcase-accessor*', 'mpa_TLB*'] do
  begin
    var Out_: string:= '';
    var Code: Integer:= TH2s18.LintFixtures(Flt, Out_);
    FRec.Add(Flt, Code = 0, 'harness exit=' + IntToStr(Code) + ' ' + Out_);
  end;
end;

procedure TDLT4fs18NamingAccessorsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs18NamingAccessorsTest.T1S18NamingAccessorsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S18NamingAccessorsCheck', ['field-name-prefix-lowercase-f*', 'method-pascalcase-accessor*', 'mpa_TLB*']);
  TDUnitX.RegisterTestFixture(TDLT4fs18NamingAccessorsTest);

end.
