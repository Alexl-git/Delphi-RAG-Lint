unit DLT.T4ds3.FpRnsPropertyWrite;

/// <summary>Twin of run_lint_fp_rns_property_write.ps1: referenced-never-set credits a field behind `write FMenus` and one behind `write SetSet` (the setter assigns it), and still reports a field behind a read-only property and one behind a setter that never assigns it (positive controls).</summary>
/// <remarks>All 4 checks (1:1). Fixture fp_rns_property_write\src.pas.txt; `lint &lt;file&gt; --rule referenced-never-set` stdout only (the runner discards stderr). Spawned engine in a scratch folder. Category t4ds3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_fp_rns_property_write.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds3')]
  TDLT4ds3FpRnsPropertyWriteTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1FpRnsPropertyWriteCheck(const pId: string);
  end;

implementation

uses
  DLT.T4ds3.Common;

procedure TDLT4ds3FpRnsPropertyWriteTest.SetupFixture;  // dl:ok duplicate-code@0c50 -- REVIEWED 2026-12-06 DTEST4D: fp_* twins are generated from one template (s3 genfp.ps1); shared steps already in Common, the remaining block is per-runner fixture data
begin
  FRec:= TC4Rec.Create;
  var O: string:= TT43.LintOnce('t4ds3fprnspropertywrite', 'fp_rns_property_write\src.pas.txt', 'fprnsprop.pas', ['--rule', 'referenced-never-set']);
  FRec.Add('FMenus behind `write FMenus` is not reported', not TT43.Hit(O, 'fprnsprop.pas', 8), O);
  FRec.Add('FSet behind `write SetSet` (setter assigns) is not reported', not TT43.Hit(O, 'fprnsprop.pas', 11), O);
  FRec.Add('FRoOnly behind a read-only property is still reported', TT43.Hit(O, 'fprnsprop.pas', 9), O);
  FRec.Add('FLazy behind `write SetLazy` (setter never assigns) is still reported', TT43.Hit(O, 'fprnsprop.pas', 10), O);
end;

procedure TDLT4ds3FpRnsPropertyWriteTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds3FpRnsPropertyWriteTest.T1FpRnsPropertyWriteCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FpRnsPropertyWriteCheck', ['FMenus behind `write FMenus` is not reported',
    'FSet behind `write SetSet` (setter assigns) is not reported',
    'FRoOnly behind a read-only property is still reported',
    'FLazy behind `write SetLazy` (setter never assigns) is still reported']);
  TDUnitX.RegisterTestFixture(TDLT4ds3FpRnsPropertyWriteTest);

end.