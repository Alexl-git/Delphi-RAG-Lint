unit DLT.V171small.RunFilter;

/// <summary>DLTester `--run:<name>` selects a name whole or at a dot boundary; a trailing `*` keeps the raw prefix
/// (TDLRunNameFilter.NameSelects).</summary>
/// <remarks>Before SMALL171 DUnitX's TNameFilter ran `--run:DLT.T4fs17.GrammarShapeAudit` AND every fixture of
/// DLT.T4fs17.GrammarShapeAudit149. Pure, no engine. Category v171small.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>NameSelects: exact, dot boundary, `*` prefix.</summary>
  [TestFixture]
  [Category('v171small')]
  TDLV171RunFilterTest = class
  public
    /// <summary>A unit name does not select a longer unit name that merely starts with it.</summary>
    [Test] procedure LongerUnitIsNotSelected;
    /// <summary>A unit name selects its own fixtures and tests (dot boundary), case-insensitively.</summary>
    [Test] procedure OwnFixtureIsSelected;
    /// <summary>The same name selects itself; an area prefix (namespace) still selects its units.</summary>
    [Test] procedure ExactAndNamespaceAreSelected;
    /// <summary>A trailing * selects by raw prefix, the longer unit included.</summary>
    [Test] procedure StarSelectsByPrefix;
    /// <summary>An empty name selects nothing.</summary>
    [Test] procedure EmptySelectsNothing;
  end;

implementation

uses
  System.SysUtils,
  DLT.RunFilter;

const
  UNIT_A = 'DLT.T4fs17.GrammarShapeAudit';
  UNIT_B = 'DLT.T4fs17.GrammarShapeAudit149';

procedure TDLV171RunFilterTest.LongerUnitIsNotSelected;
begin
  Assert.IsFalse(TDLRunNameFilter.NameSelects(UNIT_A, UNIT_B + '.TFix'), 'fixture of the longer unit');
  Assert.IsFalse(TDLRunNameFilter.NameSelects(UNIT_A, UNIT_B + '.TFix.Test1'), 'test of the longer unit');
end;

procedure TDLV171RunFilterTest.OwnFixtureIsSelected;
begin
  Assert.IsTrue(TDLRunNameFilter.NameSelects(UNIT_A, UNIT_A + '.TFix'), 'own fixture');
  Assert.IsTrue(TDLRunNameFilter.NameSelects(LowerCase(UNIT_A), UNIT_A + '.TFix.Test1'), 'own test, other case');
end;

procedure TDLV171RunFilterTest.ExactAndNamespaceAreSelected;
begin
  Assert.IsTrue(TDLRunNameFilter.NameSelects(UNIT_A + '.TFix.Test1', UNIT_A + '.TFix.Test1'), 'exact test name');
  Assert.IsTrue(TDLRunNameFilter.NameSelects('DLT.T4fs17', UNIT_B + '.TFix'), 'area namespace');
  Assert.IsFalse(TDLRunNameFilter.NameSelects(UNIT_A + '.TFix.Test1', UNIT_A + '.TFix.Test10'), 'longer test name');
end;

procedure TDLV171RunFilterTest.StarSelectsByPrefix;
begin
  Assert.IsTrue(TDLRunNameFilter.NameSelects(UNIT_A + '*', UNIT_B + '.TFix'), 'longer unit with *');
  Assert.IsTrue(TDLRunNameFilter.NameSelects(UNIT_A + '*', UNIT_A + '.TFix'), 'own unit with *');
end;

procedure TDLV171RunFilterTest.EmptySelectsNothing;
begin
  Assert.IsFalse(TDLRunNameFilter.NameSelects('', UNIT_A + '.TFix'), 'empty');
  Assert.IsFalse(TDLRunNameFilter.NameSelects('  ', UNIT_A + '.TFix'), 'blank');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171RunFilterTest);

end.