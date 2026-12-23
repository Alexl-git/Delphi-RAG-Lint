unit DLT.V240idxevid24.Tier1;

/// <summary>index-possibly-out-of-range tier 1 (2.4, AST-local): T1a `idx &gt; k` / `idx &gt;= k` sentinel
/// tests, T1b an integer index-map element as a call-derived index, T1c a call to a same-file procedure that
/// always raises as a leave, T1d `Assert(Length(A) = Length(B))` as an equal-length guard, T1e the lower side
/// of an index that copies an unwritten parameter and only steps up, T1f no hint inside a one-statement
/// indexed accessor. Each SILENT line is reported on 2.3 (RED for the right reason, checked with the 2.3.0
/// engine on 2026-12-22: 13 of 13 marked lines reported); each HIT control must still be reported.</summary>
/// <remarks>Runs the rule explicitly (`--rule`), so its OFF default does not matter. Category v240idxevid24.
/// Fixture tests\fixtures\v240\idxevid24\uIdxTier1.pas.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V240idxevid24.Kit;

type
  /// <summary>Tier-1 guard shapes of the sweep, each with its TP control.</summary>
  [TestFixture]
  [Category('v240idxevid24')]
  TDLV240IdxTier1Test = class
  strict private
    FAll: TArray<TIdxFind>;
  public
    /// <summary>Lints the fixture once with the sweep.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>A tier-1 guard shape is silent.</summary>
    /// <param name="pMarker">Marker of the line 2.3 reports.</param>
    [Test]
    [TestCase('T1a sentinel idx > 0', 'SILENT T1a')]
    [TestCase('T1b index-map element', 'SILENT T1b')]
    [TestCase('T1c noreturn Fail', 'SILENT T1c')]
    [TestCase('T1d asserted equal lengths', 'SILENT T1d')]
    [TestCase('T1e unwritten offset parameter', 'SILENT T1e')]
    [TestCase('T1f one-statement getter', 'SILENT T1f')]
    procedure GuardIsSilent(const pMarker: string);
    /// <summary>The TP control next to each shape is still reported once.</summary>
    /// <param name="pMarker">Marker of the control line.</param>
    [Test]
    [TestCase('C1a lookup without test', 'HIT C1a')]
    [TestCase('C1a2 idx > 0 on a non-derived index', 'HIT C1a2')]
    [TestCase('C1b map element without test', 'HIT C1b')]
    [TestCase('C1c procedure that only logs', 'HIT C1c')]
    [TestCase('C1d no assertion', 'HIT C1d')]
    [TestCase('C1e minus-one write', 'HIT C1e')]
    [TestCase('C1f two-statement accessor', 'HIT C1f')]
    procedure ControlFires(const pMarker: string);
  end;

implementation

const
  TIER1_UNIT = 'uIdxTier1.pas';

procedure TDLV240IdxTier1Test.SetupFixture;
begin
  FAll:= TIdxEvidKit.Lint(TIER1_UNIT, ['--rule', RULE_SWEEP]);
end;

procedure TDLV240IdxTier1Test.GuardIsSilent(const pMarker: string);
begin
  Assert.AreEqual(0, TIdxEvidKit.CountAt(TIER1_UNIT, pMarker, RULE_SWEEP, FAll), pMarker + ' silent');
end;

// positive-control: index-possibly-out-of-range
procedure TDLV240IdxTier1Test.ControlFires(const pMarker: string);
begin
  Assert.AreEqual(1, TIdxEvidKit.CountAt(TIER1_UNIT, pMarker, RULE_SWEEP, FAll), pMarker + ' reported once');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240IdxTier1Test);

end.
