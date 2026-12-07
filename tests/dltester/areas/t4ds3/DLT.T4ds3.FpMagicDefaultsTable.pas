unit DLT.T4ds3.FpMagicDefaultsTable;

/// <summary>Twin of run_lint_fp_magic_defaults_table.ps1: magic-literal is silent on a literal that is the whole rhs of an assignment to a named field (a defaults table), and still reports the same literal on a plain local and a literal that is only part of the rhs (positive controls).</summary>
/// <remarks>All 3 checks (1:1). Fixture fp_magic_defaults_table\src.pas.txt; `lint &lt;file&gt; --rule magic-literal --enable magic-literal` stdout only (the runner discards stderr). Spawned engine in a scratch folder. Category t4ds3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_fp_magic_defaults_table.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds3')]
  TDLT4ds3FpMagicDefaultsTableTest = class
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
    procedure T1FpMagicDefaultsTableCheck(const pId: string);
  end;

implementation

uses
  DLT.T4ds3.Common;

procedure TDLT4ds3FpMagicDefaultsTableTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds3fpmagicdefaultstable');
  try
    var O: string:= TT43.LintStdout(Fx, 'fp_magic_defaults_table\src.pas.txt', 'fpmagic.pas', ['--rule', 'magic-literal', '--enable', 'magic-literal']);
    FRec.Add('a literal that is the whole rhs of a named-field assignment (defaults table)', TT43.HitCount(O, 'fpmagic.pas', '17|18|19') = 0, O);
    FRec.Add('the same literal assigned to a plain local is still reported', TT43.Hit(O, 'fpmagic.pas', 27), O);  // dl:ok large-magic-number@b881 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    FRec.Add('a literal that is only PART of a field assignment rhs is still reported', TT43.Hit(O, 'fpmagic.pas', 28), O);  // dl:ok large-magic-number@a00f -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds3FpMagicDefaultsTableTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds3FpMagicDefaultsTableTest.T1FpMagicDefaultsTableCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FpMagicDefaultsTableCheck', ['a literal that is the whole rhs of a named-field assignment (defaults table)',
    'the same literal assigned to a plain local is still reported',
    'a literal that is only PART of a field assignment rhs is still reported']);
  TDUnitX.RegisterTestFixture(TDLT4ds3FpMagicDefaultsTableTest);

end.