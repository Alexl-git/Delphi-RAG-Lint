unit DLT.Doc2.P3Indent;

/// <summary>Auto-Document phase 3: an emitted doc block takes the declaration's own indentation (spaces, tabs, nested), reaches a fixed point, repairs a flattened block, and strips back to the pristine text.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_indent.ps1 (187 checks -> 187 tests). Category doc2. Scenario recorded once in SetupFixture (8 declaration shapes x 3 apply cycles, damage repair, strip round trip); every old Check is its own test by key.</remarks>

interface

uses
  DLT.Doc2.Util,
  DUnitX.TestFramework;

type
  /// <summary>run_doc_p3_indent.ps1 twin.</summary>
  [TestFixture]
  [Category('doc2')]
  TDLD2P3IndentTest = class
  strict private
    FWork: string;
    FRec: TD2Rec;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>FIXTURE UnitLevelControl : the declaration line is present and matched.</summary>
    [Test] procedure FixtureDeclUnitLevelControl;
    /// <summary>FIXTURE TwoSpaceMember : the declaration line is present and matched.</summary>
    [Test] procedure FixtureDeclTwoSpaceMember;
    /// <summary>FIXTURE DeepMember : the declaration line is present and matched.</summary>
    [Test] procedure FixtureDeclDeepMember;
    /// <summary>FIXTURE TabMember : the declaration line is present and matched.</summary>
    [Test] procedure FixtureDeclTabMember;
    /// <summary>FIXTURE ResidualMember : the declaration line is present and matched.</summary>
    [Test] procedure FixtureDeclResidualMember;
    /// <summary>FIXTURE GappedMember : the declaration line is present and matched.</summary>
    [Test] procedure FixtureDeclGappedMember;
    /// <summary>FIXTURE DamagedMember : the declaration line is present and matched.</summary>
    [Test] procedure FixtureDeclDamagedMember;
    /// <summary>FIXTURE FreshMember : the declaration line is present and matched.</summary>
    [Test] procedure FixtureDeclFreshMember;
    /// <summary>FIXTURE UnitLevelControl : the declaration's own indent is the one this twin asserts.</summary>
    [Test] procedure FixtureIndentUnitLevelControl;
    /// <summary>FIXTURE TwoSpaceMember : the declaration's own indent is the one this twin asserts.</summary>
    [Test] procedure FixtureIndentTwoSpaceMember;
    /// <summary>FIXTURE DeepMember : the declaration's own indent is the one this twin asserts.</summary>
    [Test] procedure FixtureIndentDeepMember;
    /// <summary>FIXTURE TabMember : the declaration's own indent is the one this twin asserts.</summary>
    [Test] procedure FixtureIndentTabMember;
    /// <summary>FIXTURE ResidualMember : the declaration's own indent is the one this twin asserts.</summary>
    [Test] procedure FixtureIndentResidualMember;
    /// <summary>FIXTURE GappedMember : the declaration's own indent is the one this twin asserts.</summary>
    [Test] procedure FixtureIndentGappedMember;
    /// <summary>FIXTURE DamagedMember : the declaration's own indent is the one this twin asserts.</summary>
    [Test] procedure FixtureIndentDamagedMember;
    /// <summary>FIXTURE FreshMember : the declaration's own indent is the one this twin asserts.</summary>
    [Test] procedure FixtureIndentFreshMember;
    /// <summary>FIXTURE DISCRIMINATION: the residual value line is authored at SIX spaces, not at the declaration four.</summary>
    [Test] procedure FixtureDiscResidual;
    /// <summary>FIXTURE DISCRIMINATION: the gapped summary line is authored at SIX spaces, not at the declaration four.</summary>
    [Test] procedure FixtureDiscGapped;
    /// <summary>UnitLevelControl cycle 1 : index exits 0.</summary>
    [Test] procedure SweepUnitLevelControlC1Index;
    /// <summary>UnitLevelControl cycle 1 : document --apply exits 0.</summary>
    [Test] procedure SweepUnitLevelControlC1Document;
    /// <summary>UnitLevelControl cycle 2 : index exits 0.</summary>
    [Test] procedure SweepUnitLevelControlC2Index;
    /// <summary>UnitLevelControl cycle 2 : document --apply exits 0.</summary>
    [Test] procedure SweepUnitLevelControlC2Document;
    /// <summary>UnitLevelControl cycle 3 : index exits 0.</summary>
    [Test] procedure SweepUnitLevelControlC3Index;
    /// <summary>UnitLevelControl cycle 3 : document --apply exits 0.</summary>
    [Test] procedure SweepUnitLevelControlC3Document;
    /// <summary>TwoSpaceMember cycle 1 : index exits 0.</summary>
    [Test] procedure SweepTwoSpaceMemberC1Index;
    /// <summary>TwoSpaceMember cycle 1 : document --apply exits 0.</summary>
    [Test] procedure SweepTwoSpaceMemberC1Document;
    /// <summary>TwoSpaceMember cycle 2 : index exits 0.</summary>
    [Test] procedure SweepTwoSpaceMemberC2Index;
    /// <summary>TwoSpaceMember cycle 2 : document --apply exits 0.</summary>
    [Test] procedure SweepTwoSpaceMemberC2Document;
    /// <summary>TwoSpaceMember cycle 3 : index exits 0.</summary>
    [Test] procedure SweepTwoSpaceMemberC3Index;
    /// <summary>TwoSpaceMember cycle 3 : document --apply exits 0.</summary>
    [Test] procedure SweepTwoSpaceMemberC3Document;
    /// <summary>DeepMember cycle 1 : index exits 0.</summary>
    [Test] procedure SweepDeepMemberC1Index;
    /// <summary>DeepMember cycle 1 : document --apply exits 0.</summary>
    [Test] procedure SweepDeepMemberC1Document;
    /// <summary>DeepMember cycle 2 : index exits 0.</summary>
    [Test] procedure SweepDeepMemberC2Index;
    /// <summary>DeepMember cycle 2 : document --apply exits 0.</summary>
    [Test] procedure SweepDeepMemberC2Document;
    /// <summary>DeepMember cycle 3 : index exits 0.</summary>
    [Test] procedure SweepDeepMemberC3Index;
    /// <summary>DeepMember cycle 3 : document --apply exits 0.</summary>
    [Test] procedure SweepDeepMemberC3Document;
    /// <summary>TabMember cycle 1 : index exits 0.</summary>
    [Test] procedure SweepTabMemberC1Index;
    /// <summary>TabMember cycle 1 : document --apply exits 0.</summary>
    [Test] procedure SweepTabMemberC1Document;
    /// <summary>TabMember cycle 2 : index exits 0.</summary>
    [Test] procedure SweepTabMemberC2Index;
    /// <summary>TabMember cycle 2 : document --apply exits 0.</summary>
    [Test] procedure SweepTabMemberC2Document;
    /// <summary>TabMember cycle 3 : index exits 0.</summary>
    [Test] procedure SweepTabMemberC3Index;
    /// <summary>TabMember cycle 3 : document --apply exits 0.</summary>
    [Test] procedure SweepTabMemberC3Document;
    /// <summary>ResidualMember cycle 1 : index exits 0.</summary>
    [Test] procedure SweepResidualMemberC1Index;
    /// <summary>ResidualMember cycle 1 : document --apply exits 0.</summary>
    [Test] procedure SweepResidualMemberC1Document;
    /// <summary>ResidualMember cycle 2 : index exits 0.</summary>
    [Test] procedure SweepResidualMemberC2Index;
    /// <summary>ResidualMember cycle 2 : document --apply exits 0.</summary>
    [Test] procedure SweepResidualMemberC2Document;
    /// <summary>ResidualMember cycle 3 : index exits 0.</summary>
    [Test] procedure SweepResidualMemberC3Index;
    /// <summary>ResidualMember cycle 3 : document --apply exits 0.</summary>
    [Test] procedure SweepResidualMemberC3Document;
    /// <summary>GappedMember cycle 1 : index exits 0.</summary>
    [Test] procedure SweepGappedMemberC1Index;
    /// <summary>GappedMember cycle 1 : document --apply exits 0.</summary>
    [Test] procedure SweepGappedMemberC1Document;
    /// <summary>GappedMember cycle 2 : index exits 0.</summary>
    [Test] procedure SweepGappedMemberC2Index;
    /// <summary>GappedMember cycle 2 : document --apply exits 0.</summary>
    [Test] procedure SweepGappedMemberC2Document;
    /// <summary>GappedMember cycle 3 : index exits 0.</summary>
    [Test] procedure SweepGappedMemberC3Index;
    /// <summary>GappedMember cycle 3 : document --apply exits 0.</summary>
    [Test] procedure SweepGappedMemberC3Document;
    /// <summary>DamagedMember cycle 1 : index exits 0.</summary>
    [Test] procedure SweepDamagedMemberC1Index;
    /// <summary>DamagedMember cycle 1 : document --apply exits 0.</summary>
    [Test] procedure SweepDamagedMemberC1Document;
    /// <summary>DamagedMember cycle 2 : index exits 0.</summary>
    [Test] procedure SweepDamagedMemberC2Index;
    /// <summary>DamagedMember cycle 2 : document --apply exits 0.</summary>
    [Test] procedure SweepDamagedMemberC2Document;
    /// <summary>DamagedMember cycle 3 : index exits 0.</summary>
    [Test] procedure SweepDamagedMemberC3Index;
    /// <summary>DamagedMember cycle 3 : document --apply exits 0.</summary>
    [Test] procedure SweepDamagedMemberC3Document;
    /// <summary>FreshMember cycle 1 : index exits 0.</summary>
    [Test] procedure SweepFreshMemberC1Index;
    /// <summary>FreshMember cycle 1 : document --apply exits 0.</summary>
    [Test] procedure SweepFreshMemberC1Document;
    /// <summary>FreshMember cycle 2 : index exits 0.</summary>
    [Test] procedure SweepFreshMemberC2Index;
    /// <summary>FreshMember cycle 2 : document --apply exits 0.</summary>
    [Test] procedure SweepFreshMemberC2Document;
    /// <summary>FreshMember cycle 3 : index exits 0.</summary>
    [Test] procedure SweepFreshMemberC3Index;
    /// <summary>FreshMember cycle 3 : document --apply exits 0.</summary>
    [Test] procedure SweepFreshMemberC3Document;
    /// <summary>INDENT UnitLevelControl : a doc block was written at all.</summary>
    [Test] procedure IndentWrittenUnitLevelControl;
    /// <summary>INDENT UnitLevelControl : every /// line's leading whitespace is EXACTLY the declaration's.</summary>
    [Test] procedure IndentExactUnitLevelControl;
    /// <summary>INDENT TwoSpaceMember : a doc block was written at all.</summary>
    [Test] procedure IndentWrittenTwoSpaceMember;
    /// <summary>INDENT TwoSpaceMember : every /// line's leading whitespace is EXACTLY the declaration's.</summary>
    [Test] procedure IndentExactTwoSpaceMember;
    /// <summary>INDENT DeepMember : a doc block was written at all.</summary>
    [Test] procedure IndentWrittenDeepMember;
    /// <summary>INDENT DeepMember : every /// line's leading whitespace is EXACTLY the declaration's.</summary>
    [Test] procedure IndentExactDeepMember;
    /// <summary>INDENT TabMember : a doc block was written at all.</summary>
    [Test] procedure IndentWrittenTabMember;
    /// <summary>INDENT TabMember : every /// line's leading whitespace is EXACTLY the declaration's.</summary>
    [Test] procedure IndentExactTabMember;
    /// <summary>INDENT ResidualMember : a doc block was written at all.</summary>
    [Test] procedure IndentWrittenResidualMember;
    /// <summary>INDENT ResidualMember : every /// line's leading whitespace is EXACTLY the declaration's.</summary>
    [Test] procedure IndentExactResidualMember;
    /// <summary>INDENT GappedMember : a doc block was written at all.</summary>
    [Test] procedure IndentWrittenGappedMember;
    /// <summary>INDENT GappedMember : every /// line's leading whitespace is EXACTLY the declaration's.</summary>
    [Test] procedure IndentExactGappedMember;
    /// <summary>INDENT DamagedMember : a doc block was written at all.</summary>
    [Test] procedure IndentWrittenDamagedMember;
    /// <summary>INDENT DamagedMember : every /// line's leading whitespace is EXACTLY the declaration's.</summary>
    [Test] procedure IndentExactDamagedMember;
    /// <summary>INDENT FreshMember : a doc block was written at all.</summary>
    [Test] procedure IndentWrittenFreshMember;
    /// <summary>INDENT FreshMember : every /// line's leading whitespace is EXACTLY the declaration's.</summary>
    [Test] procedure IndentExactFreshMember;
    /// <summary>TAB TabMember : the indentation is a literal TAB, not spaces.</summary>
    [Test] procedure TabLiteral;
    /// <summary>TAB TabMember : no emitted line was tab-expanded into spaces.</summary>
    [Test] procedure TabNotExpanded;
    /// <summary>CONTROL UnitLevelControl : the block is still flush at column 0.</summary>
    [Test] procedure ControlColumnZero;
    /// <summary>CONTROL UnitLevelControl : the hand-written summary survived verbatim.</summary>
    [Test] procedure ControlSummarySurvived;
    /// <summary>RESIDUAL ResidualMember : the unmodeled value line is carried through at the member indent, verbatim.</summary>
    [Test] procedure ResidualVerbatim;
    /// <summary>RESIDUAL ResidualMember : it is NOT double-indented (no 8-space copy).</summary>
    [Test] procedure ResidualNotDoubleIndented;
    /// <summary>RESIDUAL ResidualMember : it appears EXACTLY once.</summary>
    [Test] procedure ResidualExactlyOnce;
    /// <summary>RESIDUAL ResidualMember : the real summary is there too, at the member indent.</summary>
    [Test] procedure ResidualSummary;
    /// <summary>GAPPED GappedMember : re-indented to the declaration's four spaces (not left at the comment's six).</summary>
    [Test] procedure GappedReindented;
    /// <summary>GAPPED GappedMember : the blank line between comment and declaration survives.</summary>
    [Test] procedure GappedBlankSurvives;
    /// <summary>FRESH FreshMember : a facts block was genuinely written.</summary>
    [Test] procedure FreshBlockWritten;
    /// <summary>FRESH FreshMember : every line of the NEW block sits at the member's four spaces.</summary>
    [Test] procedure FreshIndented;
    /// <summary>UnitLevelControl cycle-1 action is pinned.</summary>
    [Test] procedure PinActionUnitLevelControl;
    /// <summary>UnitLevelControl reaches a FIXED POINT from cycle 1 (c1 == c2 == c3).</summary>
    [Test] procedure FixedPointUnitLevelControl;
    /// <summary>UnitLevelControl cycle-2 apply makes NO edit (a 2nd apply is a zero-byte diff).</summary>
    [Test] procedure Cycle2NoEditUnitLevelControl;
    /// <summary>UnitLevelControl cycle-3 apply makes NO edit.</summary>
    [Test] procedure Cycle3NoEditUnitLevelControl;
    /// <summary>UnitLevelControl a real facts block with Called from was written.</summary>
    [Test] procedure CalledFromWrittenUnitLevelControl;
    /// <summary>TwoSpaceMember cycle-1 action is pinned.</summary>
    [Test] procedure PinActionTwoSpaceMember;
    /// <summary>TwoSpaceMember reaches a FIXED POINT from cycle 1 (c1 == c2 == c3).</summary>
    [Test] procedure FixedPointTwoSpaceMember;
    /// <summary>TwoSpaceMember cycle-2 apply makes NO edit (a 2nd apply is a zero-byte diff).</summary>
    [Test] procedure Cycle2NoEditTwoSpaceMember;
    /// <summary>TwoSpaceMember cycle-3 apply makes NO edit.</summary>
    [Test] procedure Cycle3NoEditTwoSpaceMember;
    /// <summary>TwoSpaceMember a real facts block with Called from was written.</summary>
    [Test] procedure CalledFromWrittenTwoSpaceMember;
    /// <summary>DeepMember cycle-1 action is pinned.</summary>
    [Test] procedure PinActionDeepMember;
    /// <summary>DeepMember reaches a FIXED POINT from cycle 1 (c1 == c2 == c3).</summary>
    [Test] procedure FixedPointDeepMember;
    /// <summary>DeepMember cycle-2 apply makes NO edit (a 2nd apply is a zero-byte diff).</summary>
    [Test] procedure Cycle2NoEditDeepMember;
    /// <summary>DeepMember cycle-3 apply makes NO edit.</summary>
    [Test] procedure Cycle3NoEditDeepMember;
    /// <summary>DeepMember a real facts block with Called from was written.</summary>
    [Test] procedure CalledFromWrittenDeepMember;
    /// <summary>TabMember cycle-1 action is pinned.</summary>
    [Test] procedure PinActionTabMember;
    /// <summary>TabMember reaches a FIXED POINT from cycle 1 (c1 == c2 == c3).</summary>
    [Test] procedure FixedPointTabMember;
    /// <summary>TabMember cycle-2 apply makes NO edit (a 2nd apply is a zero-byte diff).</summary>
    [Test] procedure Cycle2NoEditTabMember;
    /// <summary>TabMember cycle-3 apply makes NO edit.</summary>
    [Test] procedure Cycle3NoEditTabMember;
    /// <summary>TabMember a real facts block with Called from was written.</summary>
    [Test] procedure CalledFromWrittenTabMember;
    /// <summary>ResidualMember cycle-1 action is pinned.</summary>
    [Test] procedure PinActionResidualMember;
    /// <summary>ResidualMember reaches a FIXED POINT from cycle 1 (c1 == c2 == c3).</summary>
    [Test] procedure FixedPointResidualMember;
    /// <summary>ResidualMember cycle-2 apply makes NO edit (a 2nd apply is a zero-byte diff).</summary>
    [Test] procedure Cycle2NoEditResidualMember;
    /// <summary>ResidualMember cycle-3 apply makes NO edit.</summary>
    [Test] procedure Cycle3NoEditResidualMember;
    /// <summary>ResidualMember a real facts block with Called from was written.</summary>
    [Test] procedure CalledFromWrittenResidualMember;
    /// <summary>GappedMember cycle-1 action is pinned.</summary>
    [Test] procedure PinActionGappedMember;
    /// <summary>GappedMember reaches a FIXED POINT from cycle 1 (c1 == c2 == c3).</summary>
    [Test] procedure FixedPointGappedMember;
    /// <summary>GappedMember cycle-2 apply makes NO edit (a 2nd apply is a zero-byte diff).</summary>
    [Test] procedure Cycle2NoEditGappedMember;
    /// <summary>GappedMember cycle-3 apply makes NO edit.</summary>
    [Test] procedure Cycle3NoEditGappedMember;
    /// <summary>GappedMember a real facts block with Called from was written.</summary>
    [Test] procedure CalledFromWrittenGappedMember;
    /// <summary>DamagedMember cycle-1 action is pinned.</summary>
    [Test] procedure PinActionDamagedMember;
    /// <summary>DamagedMember reaches a FIXED POINT from cycle 1 (c1 == c2 == c3).</summary>
    [Test] procedure FixedPointDamagedMember;
    /// <summary>DamagedMember cycle-2 apply makes NO edit (a 2nd apply is a zero-byte diff).</summary>
    [Test] procedure Cycle2NoEditDamagedMember;
    /// <summary>DamagedMember cycle-3 apply makes NO edit.</summary>
    [Test] procedure Cycle3NoEditDamagedMember;
    /// <summary>DamagedMember a real facts block with Called from was written.</summary>
    [Test] procedure CalledFromWrittenDamagedMember;
    /// <summary>FreshMember cycle-1 action is pinned.</summary>
    [Test] procedure PinActionFreshMember;
    /// <summary>FreshMember reaches a FIXED POINT from cycle 1 (c1 == c2 == c3).</summary>
    [Test] procedure FixedPointFreshMember;
    /// <summary>FreshMember cycle-2 apply makes NO edit (a 2nd apply is a zero-byte diff).</summary>
    [Test] procedure Cycle2NoEditFreshMember;
    /// <summary>FreshMember cycle-3 apply makes NO edit.</summary>
    [Test] procedure Cycle3NoEditFreshMember;
    /// <summary>FreshMember a real facts block with Called from was written.</summary>
    [Test] procedure CalledFromWrittenFreshMember;
    /// <summary>DAMAGE SETUP: the DamagedMember declaration was located for the de-indent.</summary>
    [Test] procedure DamageSetupLocated;
    /// <summary>DAMAGE SETUP: the block was flattened to column 0 (simulating a pre-fix build).</summary>
    [Test] procedure DamageSetupFlattened;
    /// <summary>DAMAGE REPAIR SETUP: index exits 0.</summary>
    [Test] procedure DamageRepairIndex;
    /// <summary>DAMAGE REPAIR: document --apply exits 0.</summary>
    [Test] procedure DamageRepairExit;
    /// <summary>DAMAGE REPAIR: the engine EMITS an edit for a body-identical but de-indented block.</summary>
    [Test] procedure DamageRepairEmitsEdit;
    /// <summary>DAMAGE REPAIR: the restored block is BYTE-IDENTICAL to the correctly-indented one.</summary>
    [Test] procedure DamageRepairIdentical;
    /// <summary>DAMAGE CONVERGES SETUP: index exits 0.</summary>
    [Test] procedure DamageConvergesIndex;
    /// <summary>DAMAGE CONVERGES: document --apply exits 0.</summary>
    [Test] procedure DamageConvergesExit;
    /// <summary>DAMAGE CONVERGES: the very next apply makes NO edit.</summary>
    [Test] procedure DamageConvergesNoEdit;
    /// <summary>DAMAGE CONVERGES: and the file is byte-unchanged by it.</summary>
    [Test] procedure DamageConvergesUnchanged;
    /// <summary>STRIP UnitLevelControl : index exits 0.</summary>
    [Test] procedure StripUnitLevelControlIndex;
    /// <summary>STRIP UnitLevelControl : document --strip --apply exits 0.</summary>
    [Test] procedure StripUnitLevelControlExit;
    /// <summary>STRIP UnitLevelControl : no engine residue survives the strip (an indented block is still fully strippable).</summary>
    [Test] procedure StripUnitLevelControlNoResidue;
    /// <summary>STRIP UnitLevelControl : no leftover remarks wrapper.</summary>
    [Test] procedure StripUnitLevelControlNoRemarks;
    /// <summary>STRIP TwoSpaceMember : index exits 0.</summary>
    [Test] procedure StripTwoSpaceMemberIndex;
    /// <summary>STRIP TwoSpaceMember : document --strip --apply exits 0.</summary>
    [Test] procedure StripTwoSpaceMemberExit;
    /// <summary>STRIP TwoSpaceMember : no engine residue survives the strip (an indented block is still fully strippable).</summary>
    [Test] procedure StripTwoSpaceMemberNoResidue;
    /// <summary>STRIP TwoSpaceMember : no leftover remarks wrapper.</summary>
    [Test] procedure StripTwoSpaceMemberNoRemarks;
    /// <summary>STRIP DeepMember : index exits 0.</summary>
    [Test] procedure StripDeepMemberIndex;
    /// <summary>STRIP DeepMember : document --strip --apply exits 0.</summary>
    [Test] procedure StripDeepMemberExit;
    /// <summary>STRIP DeepMember : no engine residue survives the strip (an indented block is still fully strippable).</summary>
    [Test] procedure StripDeepMemberNoResidue;
    /// <summary>STRIP DeepMember : no leftover remarks wrapper.</summary>
    [Test] procedure StripDeepMemberNoRemarks;
    /// <summary>STRIP TabMember : index exits 0.</summary>
    [Test] procedure StripTabMemberIndex;
    /// <summary>STRIP TabMember : document --strip --apply exits 0.</summary>
    [Test] procedure StripTabMemberExit;
    /// <summary>STRIP TabMember : no engine residue survives the strip (an indented block is still fully strippable).</summary>
    [Test] procedure StripTabMemberNoResidue;
    /// <summary>STRIP TabMember : no leftover remarks wrapper.</summary>
    [Test] procedure StripTabMemberNoRemarks;
    /// <summary>STRIP ResidualMember : index exits 0.</summary>
    [Test] procedure StripResidualMemberIndex;
    /// <summary>STRIP ResidualMember : document --strip --apply exits 0.</summary>
    [Test] procedure StripResidualMemberExit;
    /// <summary>STRIP ResidualMember : no engine residue survives the strip (an indented block is still fully strippable).</summary>
    [Test] procedure StripResidualMemberNoResidue;
    /// <summary>STRIP ResidualMember : no leftover remarks wrapper.</summary>
    [Test] procedure StripResidualMemberNoRemarks;
    /// <summary>STRIP GappedMember : index exits 0.</summary>
    [Test] procedure StripGappedMemberIndex;
    /// <summary>STRIP GappedMember : document --strip --apply exits 0.</summary>
    [Test] procedure StripGappedMemberExit;
    /// <summary>STRIP GappedMember : no engine residue survives the strip (an indented block is still fully strippable).</summary>
    [Test] procedure StripGappedMemberNoResidue;
    /// <summary>STRIP GappedMember : no leftover remarks wrapper.</summary>
    [Test] procedure StripGappedMemberNoRemarks;
    /// <summary>STRIP FreshMember : index exits 0.</summary>
    [Test] procedure StripFreshMemberIndex;
    /// <summary>STRIP FreshMember : document --strip --apply exits 0.</summary>
    [Test] procedure StripFreshMemberExit;
    /// <summary>STRIP FreshMember : no engine residue survives the strip (an indented block is still fully strippable).</summary>
    [Test] procedure StripFreshMemberNoResidue;
    /// <summary>STRIP FreshMember : no leftover remarks wrapper.</summary>
    [Test] procedure StripFreshMemberNoRemarks;
    /// <summary>STRIP FreshMember : the entire engine-written block is gone.</summary>
    [Test] procedure StripFreshGone;
    /// <summary>STRIP UnitLevelControl : the stripped block is BYTE-IDENTICAL to pristine (indentation included).</summary>
    [Test] procedure StripPristineUnitLevelControl;
    /// <summary>STRIP TwoSpaceMember : the stripped block is BYTE-IDENTICAL to pristine (indentation included).</summary>
    [Test] procedure StripPristineTwoSpaceMember;
    /// <summary>STRIP DeepMember : the stripped block is BYTE-IDENTICAL to pristine (indentation included).</summary>
    [Test] procedure StripPristineDeepMember;
    /// <summary>STRIP TabMember : the stripped block is BYTE-IDENTICAL to pristine (indentation included).</summary>
    [Test] procedure StripPristineTabMember;
    /// <summary>STRIP ResidualMember : the author's unmodeled value line comes back, at the member indent.</summary>
    [Test] procedure StripResidualBack;
    /// <summary>STRIP GappedMember : PINNED -- strip does NOT restore the pristine six-space indent (a marker-keyed strip cannot undo a re-indent).</summary>
    [Test] procedure StripGappedPinned;
    /// <summary>ASCII UnitLevelControl : every emitted /// line is 7-bit ASCII.</summary>
    [Test] procedure AsciiUnitLevelControl;
    /// <summary>ASCII TwoSpaceMember : every emitted /// line is 7-bit ASCII.</summary>
    [Test] procedure AsciiTwoSpaceMember;
    /// <summary>ASCII DeepMember : every emitted /// line is 7-bit ASCII.</summary>
    [Test] procedure AsciiDeepMember;
    /// <summary>ASCII TabMember : every emitted /// line is 7-bit ASCII.</summary>
    [Test] procedure AsciiTabMember;
    /// <summary>ASCII ResidualMember : every emitted /// line is 7-bit ASCII.</summary>
    [Test] procedure AsciiResidualMember;
    /// <summary>ASCII GappedMember : every emitted /// line is 7-bit ASCII.</summary>
    [Test] procedure AsciiGappedMember;
    /// <summary>ASCII DamagedMember : every emitted /// line is 7-bit ASCII.</summary>
    [Test] procedure AsciiDamagedMember;
    /// <summary>ASCII FreshMember : every emitted /// line is 7-bit ASCII.</summary>
    [Test] procedure AsciiFreshMember;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.FX,
  DLT.WorkDir,
  DLT.Process;

type
  TShape = record
    Name, QName, Decl, Indent, Act: string;
  end;

  TSweep = record
    Scratch, Target, Db: string;
    Md5s: TArray<string>;
    Actions: TArray<string>;
    Block: TArray<string>;
    Stripped: TArray<string>;
  end;

const
  CYCLES = 3;
  IX_DAMAGED = 6;
  IX_TAB = 3;
  MD5_SHOWN = 8;
  MAX_ASCII = 126;
  TAB_CHAR = #9;
  RESIDUAL_VALUE = '/// <value>Hand-written value tag; unmodeled, must survive verbatim.</value>';

procedure AddShape(var pList: TArray<TShape>; const pName, pQName, pDecl, pIndent, pAct: string);
begin
  var S: TShape;
  S.Name:= pName;
  S.QName:= pQName;
  S.Decl:= pDecl;
  S.Indent:= pIndent;
  S.Act:= pAct;
  pList:= pList + [S];
end;

function Shapes: TArray<TShape>;
begin
  Result:= nil;
  AddShape(Result, 'UnitLevelControl', 'indent.UnitLevelControl', '^procedure UnitLevelControl;', '', 'extended');
  AddShape(Result, 'TwoSpaceMember', 'indent.TTwoSpace.TwoSpaceMember', '^  procedure TwoSpaceMember;', '  ', 'extended');
  AddShape(Result, 'DeepMember', 'indent.TOuter.TInner.DeepMember', '^        procedure DeepMember;', '        ', 'extended');
  AddShape(Result, 'TabMember', 'indent.TTabbed.TabMember', '^\tprocedure TabMember;', #9, 'extended');
  AddShape(Result, 'ResidualMember', 'indent.TResidual.ResidualMember', '^    procedure ResidualMember;', '    ', 'extended');
  AddShape(Result, 'GappedMember', 'indent.TGapped.GappedMember', '^    procedure GappedMember;', '    ', 'extended');
  AddShape(Result, 'DamagedMember', 'indent.TDamaged.DamagedMember', '^    procedure DamagedMember;', '    ', 'extended');
  AddShape(Result, 'FreshMember', 'indent.TFresh.FreshMember', '^    procedure FreshMember;', '    ', 'created');
end;

function LeadWs(const pText: string): string;
begin
  Result:= pText.Substring(0, pText.Length - pText.TrimLeft.Length);
end;

function ShowWs(const pText: string): string;
begin
  Result:= pText.Replace(TAB_CHAR, '<TAB>').Replace(' ', '<SP>');
end;

function Md8(const pPath: string): string;
begin
  Result:= TD2.Md5(pPath).Substring(0, MD5_SHOWN);
end;

function JoinLf(const pLines: TArray<string>): string;
begin
  Result:= string.Join(#10, pLines);
end;

function JoinBar(const pLines: TArray<string>): string;
begin
  Result:= string.Join(' | ', pLines);
end;

function CountMatch(const pLines: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if TRegEx.IsMatch(L, pPattern) then
      Inc(Result);
end;

function Holds(const pLines: TArray<string>; const pLine: string): Boolean;
begin
  Result:= False;
  for var L: string in pLines do
    if L = pLine then
      Exit(True);
end;

function Offenders(const pLines: TArray<string>; const pWant: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pLines do
    if LeadWs(L) <> pWant then
      Result:= Result + ['[' + ShowWs(LeadWs(L)) + ']' + L.Trim];
end;

function DocBlockLines(const pLines: TArray<string>; const pDecl: string): TArray<string>;
begin
  Result:= nil;
  var Idx: Integer:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if TRegEx.IsMatch(pLines[I], pDecl) then
    begin
      Idx:= I;
      Break;
    end;
  if Idx < 0 then Exit;
  var J: Integer:= Idx - 1;
  if (J >= 0) and (pLines[J].Trim = '') then Dec(J);
  while (J >= 0) and TRegEx.IsMatch(pLines[J], '^\s*///') do
  begin
    Result:= [pLines[J]] + Result;
    Dec(J);
  end;
end;

function FirstIndex(const pLines: TArray<string>; const pPattern: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if TRegEx.IsMatch(pLines[I], pPattern) then
      Exit(I);
end;

function RunSweep(pRec: TD2Rec; const pRoot, pFixture, pSlug: string; const pShape: TShape): TSweep;
begin
  Result.Scratch:= TPath.Combine(pRoot, pSlug);
  TDirectory.CreateDirectory(Result.Scratch);
  Result.Target:= TPath.Combine(Result.Scratch, 'indent.pas');
  Result.Db:= TPath.Combine(Result.Scratch, 'q.sqlite');
  TFile.Copy(pFixture, Result.Target, True);
  Result.Md5s:= [Md8(Result.Target)];
  Result.Actions:= nil;
  for var Cycle: Integer:= 1 to CYCLES do
  begin
    var Key: string:= 'sweep|' + pShape.Name + '|c' + IntToStr(Cycle);
    var Rc: Integer:= TDLEngine.Run(['index', Result.Scratch, '--db', Result.Db], Result.Scratch).ExitCode;
    pRec.Check(Key + '|index', Rc = 0, 'index exit ' + IntToStr(Rc));
    var R: TDLProcResult:= TFX.Document(['document', '--qname', pShape.QName, '--db', Result.Db, '--apply', '--json'], Result.Scratch);
    pRec.Check(Key + '|doc', R.ExitCode = 0, R.StdOut);
    var A: string:= '?';
    var M: TMatch:= TRegEx.Match(R.StdOut, '"action":"(\w+)"');
    if M.Success then A:= M.Groups[1].Value;
    M:= TRegEx.Match(R.StdOut, '"edits":(\d+)');
    if M.Success then A:= A + '/' + M.Groups[1].Value;
    Result.Actions:= Result.Actions + [A];
    Result.Md5s:= Result.Md5s + [Md8(Result.Target)];
  end;
end;

procedure RunScenario(pRec: TD2Rec; const pRoot, pFixture: string);
begin
  var Sh: TArray<TShape>:= Shapes;
  var PristineLines: TArray<string>:= TFile.ReadAllLines(pFixture);
  var Pristine: TArray<TArray<string>>;
  SetLength(Pristine, Length(Sh));
  var Res: TArray<TSweep>;
  SetLength(Res, Length(Sh));
  for var I: Integer:= 0 to High(Sh) do
    Pristine[I]:= DocBlockLines(PristineLines, Sh[I].Decl);

  for var I: Integer:= 0 to High(Sh) do
    pRec.Check('fx-decl|' + Sh[I].Name, CountMatch(PristineLines, Sh[I].Decl) > 0, Sh[I].Decl);
  for var I: Integer:= 0 to High(Sh) do
  begin
    var Ix: Integer:= FirstIndex(PristineLines, Sh[I].Decl);
    var Own: string:= '';
    if Ix >= 0 then Own:= LeadWs(PristineLines[Ix]);
    pRec.Check('fx-indent|' + Sh[I].Name, (Ix >= 0) and (Own = Sh[I].Indent), 'declared=[' + ShowWs(Own) + '] asserted=[' + ShowWs(Sh[I].Indent) + ']');
  end;
  for var Pair: string in ['residual=<value>Hand-written value tag', 'gapped=Separated from its declaration'] do
  begin
    var P: TArray<string>:= Pair.Split(['='], 2);
    var Ix: Integer:= FirstIndex(PristineLines, '^\s*///.*' + TRegEx.Escape(P[1]));
    var Own: string:= '';
    if Ix >= 0 then Own:= LeadWs(PristineLines[Ix]);
    pRec.Check('fx-disc|' + P[0], (Ix >= 0) and (Own = '      ') and (Own <> '    '), 'authored=[' + ShowWs(Own) + ']');
  end;

  for var I: Integer:= 0 to High(Sh) do
  begin
    Res[I]:= RunSweep(pRec, pRoot, pFixture, 's' + Format('%.2d', [I + 1]), Sh[I]);
    Res[I].Block:= DocBlockLines(TFile.ReadAllLines(Res[I].Target), Sh[I].Decl);
  end;

  for var I: Integer:= 0 to High(Sh) do
  begin
    pRec.Check('indent-written|' + Sh[I].Name, Length(Res[I].Block) > 0, 'count=' + IntToStr(Length(Res[I].Block)));
    var Wrong: TArray<string>:= Offenders(Res[I].Block, Sh[I].Indent);
    pRec.Check('indent-exact|' + Sh[I].Name, (Length(Res[I].Block) > 0) and (Length(Wrong) = 0), 'want=[' + ShowWs(Sh[I].Indent) + '] offenders=' + JoinBar(Wrong));
  end;

  var Tab: TArray<string>:= Res[3].Block;
  var TabN: Integer:= 0;
  for var L: string in Tab do
    if L.StartsWith(TAB_CHAR) then
      Inc(TabN);
  pRec.Check('tab-literal', (Length(Tab) > 0) and (TabN = Length(Tab)), JoinBar(Tab));
  pRec.Check('tab-notexpanded', (Length(Tab) > 0) and (CountMatch(Tab, '^ ') = 0), JoinBar(Tab));

  var Ctl: TArray<string>:= Res[0].Block;
  pRec.Check('control-col0', (Length(Ctl) > 0) and (CountMatch(Ctl, '^\s') = 0), JoinBar(Ctl));
  pRec.Check('control-summary', Holds(Ctl, '/// <summary>Unit-level control: this comment sits at column 0 and must STAY'), JoinBar(Ctl));

  var Rsd: TArray<string>:= Res[4].Block;
  pRec.Check('residual-verbatim', Holds(Rsd, '    ' + RESIDUAL_VALUE), JoinBar(Rsd));
  pRec.Check('residual-notdouble', (Length(Rsd) > 0) and not Holds(Rsd, '        ' + RESIDUAL_VALUE), JoinBar(Rsd));
  pRec.Check('residual-once', CountMatch(Rsd, TRegEx.Escape('<value>Hand-written value tag')) = 1, JoinBar(Rsd));
  pRec.Check('residual-summary', Holds(Rsd, '    /// <summary>Carries an unmodeled tag beside a real summary.</summary>'), JoinBar(Rsd));

  var Gap: TArray<string>:= Res[5].Block;
  pRec.Check('gapped-reindent', (Length(Gap) > 0) and (Length(Offenders(Gap, '    ')) = 0), JoinBar(Gap));
  var GapAll: TArray<string>:= TFile.ReadAllLines(Res[5].Target);
  var GapIx: Integer:= FirstIndex(GapAll, Sh[5].Decl);
  var GapAbove: string:= '<declaration not found>';
  if GapIx >= 1 then GapAbove:= GapAll[GapIx - 1];
  pRec.Check('gapped-blank', (GapIx >= 1) and (GapAbove.Trim = ''), 'decl at ' + IntToStr(GapIx + 1) + ', line above [' + ShowWs(GapAbove) + ']');

  var Fr: TArray<string>:= Res[7].Block;
  pRec.Check('fresh-block', TRegEx.IsMatch(JoinLf(Fr), '(?s)<!-- drag-lint:auto BEGIN -->.*Called from:.*indent\.CallsMembers'), JoinBar(Fr));
  pRec.Check('fresh-indent', (Length(Fr) > 0) and (Length(Offenders(Fr, '    ')) = 0), JoinBar(Fr));

  for var I: Integer:= 0 to High(Sh) do
  begin
    var R: TSweep:= Res[I];
    pRec.Check('pin-act|' + Sh[I].Name, TRegEx.IsMatch(R.Actions[0], '^' + TRegEx.Escape(Sh[I].Act) + '/'), 'actual=' + R.Actions[0]);
    pRec.Check('fixed-point|' + Sh[I].Name, (R.Md5s[1] = R.Md5s[2]) and (R.Md5s[2] = R.Md5s[3]), 'md5=' + string.Join(' ', R.Md5s));
    pRec.Check('c2-noedit|' + Sh[I].Name, TRegEx.IsMatch(R.Actions[1], '/0$'), string.Join(' ', R.Actions));
    pRec.Check('c3-noedit|' + Sh[I].Name, TRegEx.IsMatch(R.Actions[2], '/0$'), string.Join(' ', R.Actions));
    pRec.Check('calledfrom|' + Sh[I].Name, TRegEx.IsMatch(JoinLf(R.Block), '(?s)<!-- drag-lint:auto BEGIN -->.*Called from:'), JoinBar(R.Block));
  end;

  // OPTION (B): a block an earlier build flattened is deliberately re-indented
  var Dr: TSweep:= Res[6];
  var GoodBlock: TArray<string>:= Dr.Block;
  var All: TArray<string>:= TFile.ReadAllLines(Dr.Target);
  var DeclIx: Integer:= FirstIndex(All, Sh[6].Decl);
  pRec.Check('damage-setup-located', DeclIx >= 0, 'declIx=' + IntToStr(DeclIx));
  var Flattened: Integer:= 0;
  var K: Integer:= DeclIx - 1;
  while (K >= 0) and TRegEx.IsMatch(All[K], '^\s*///') do
  begin
    All[K]:= All[K].TrimLeft;
    Inc(Flattened);
    Dec(K);
  end;
  pRec.Check('damage-setup-flattened', (Flattened > 0) and (Flattened = Length(GoodBlock)), 'flattened=' + IntToStr(Flattened) + ' blockCount=' + IntToStr(Length(GoodBlock)));
  TFile.WriteAllLines(Dr.Target, All, TEncoding.ASCII);
  pRec.Check('damage-repair-index', TDLEngine.Run(['index', Dr.Scratch, '--db', Dr.Db], Dr.Scratch).ExitCode = 0);
  var RJ: TDLProcResult:= TFX.Document(['document', '--qname', Sh[6].QName, '--db', Dr.Db, '--apply', '--json'], Dr.Scratch);
  pRec.Check('damage-repair-exit', RJ.ExitCode = 0, RJ.StdOut);
  pRec.Check('damage-repair-edit', RJ.StdOut.Contains('"action":"extended"') and not RJ.StdOut.Contains('"edits":0'), RJ.StdOut);
  var After: TArray<string>:= DocBlockLines(TFile.ReadAllLines(Dr.Target), Sh[6].Decl);
  pRec.Check('damage-repair-identical', JoinLf(After) = JoinLf(GoodBlock), 'want=[' + JoinBar(GoodBlock) + '] got=[' + JoinBar(After) + ']');
  var Md5Repair: string:= Md8(Dr.Target);
  pRec.Check('damage-conv-index', TDLEngine.Run(['index', Dr.Scratch, '--db', Dr.Db], Dr.Scratch).ExitCode = 0);
  var RJ2: TDLProcResult:= TFX.Document(['document', '--qname', Sh[6].QName, '--db', Dr.Db, '--apply', '--json'], Dr.Scratch);
  pRec.Check('damage-conv-exit', RJ2.ExitCode = 0, RJ2.StdOut);
  pRec.Check('damage-conv-noedit', RJ2.StdOut.Contains('"edits":0'), RJ2.StdOut);
  pRec.Check('damage-conv-unchanged', Md8(Dr.Target) = Md5Repair, 'before=' + Md5Repair + ' after=' + Md8(Dr.Target));

  // STRIP round trip: an indented engine block must still be strippable
  for var I: Integer:= 0 to High(Sh) do
  begin
    if I = IX_DAMAGED then Continue;
    var R: TSweep:= Res[I];
    pRec.Check('strip|' + Sh[I].Name + '|index', TDLEngine.Run(['index', R.Scratch, '--db', R.Db], R.Scratch).ExitCode = 0);
    var SR: TDLProcResult:= TFX.Document(['document', '--qname', Sh[I].QName, '--db', R.Db, '--strip', '--apply'], R.Scratch);
    pRec.Check('strip|' + Sh[I].Name + '|exit', SR.ExitCode = 0, SR.StdOut);
    Res[I].Stripped:= DocBlockLines(TFile.ReadAllLines(R.Target), Sh[I].Decl);
    pRec.Check('strip|' + Sh[I].Name + '|residue', not JoinLf(Res[I].Stripped).Contains('drag-lint:auto'), JoinBar(Res[I].Stripped));
    pRec.Check('strip|' + Sh[I].Name + '|remarks', not JoinLf(Res[I].Stripped).Contains('<remarks>'), JoinBar(Res[I].Stripped));
  end;
  pRec.Check('strip-fresh-gone', Length(Res[7].Stripped) = 0, JoinBar(Res[7].Stripped));
  for var I: Integer:= 0 to IX_TAB do
    pRec.Check('strip-pristine|' + Sh[I].Name, (Length(Pristine[I]) > 0) and (JoinLf(Res[I].Stripped) = JoinLf(Pristine[I])), 'pristine=[' + JoinBar(Pristine[I]) + '] after=[' + JoinBar(Res[I].Stripped) + ']');
  pRec.Check('strip-residual', Holds(Res[4].Stripped, '    ' + RESIDUAL_VALUE), JoinBar(Res[4].Stripped));
  pRec.Check('strip-gapped-pinned', (Length(Res[5].Stripped) > 0) and (Length(Offenders(Res[5].Stripped, '    ')) = 0), JoinBar(Res[5].Stripped));

  for var I: Integer:= 0 to High(Sh) do
  begin
    var Bad: Integer:= 0;
    for var L: string in TFile.ReadAllLines(Res[I].Target) do
      if TRegEx.IsMatch(L, '^\s*///') then
        for var Ch: Char in L do
          if Ord(Ch) > MAX_ASCII then
          begin
            Inc(Bad);
            Break;
          end;
    pRec.Check('ascii|' + Sh[I].Name, Bad = 0, IntToStr(Bad) + ' lines');
  end;
end;

procedure TDLD2P3IndentTest.SetupFixture;
begin
  FRec:= TD2Rec.Create;
  FWork:= TDLWorkDir.New('d2indent');
  RunScenario(FRec, FWork, TFX.Fixture('tests\autodoc\fixtures\docp3\indent.pas'));
end;

procedure TDLD2P3IndentTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLD2P3IndentTest.FixtureDeclUnitLevelControl;
begin
  Assert.IsTrue(FRec.Passed('fx-decl|UnitLevelControl'), FRec.Detail('fx-decl|UnitLevelControl'));
end;

procedure TDLD2P3IndentTest.FixtureDeclTwoSpaceMember;
begin
  Assert.IsTrue(FRec.Passed('fx-decl|TwoSpaceMember'), FRec.Detail('fx-decl|TwoSpaceMember'));
end;

procedure TDLD2P3IndentTest.FixtureDeclDeepMember;
begin
  Assert.IsTrue(FRec.Passed('fx-decl|DeepMember'), FRec.Detail('fx-decl|DeepMember'));
end;

procedure TDLD2P3IndentTest.FixtureDeclTabMember;
begin
  Assert.IsTrue(FRec.Passed('fx-decl|TabMember'), FRec.Detail('fx-decl|TabMember'));
end;

procedure TDLD2P3IndentTest.FixtureDeclResidualMember;
begin
  Assert.IsTrue(FRec.Passed('fx-decl|ResidualMember'), FRec.Detail('fx-decl|ResidualMember'));
end;

procedure TDLD2P3IndentTest.FixtureDeclGappedMember;
begin
  Assert.IsTrue(FRec.Passed('fx-decl|GappedMember'), FRec.Detail('fx-decl|GappedMember'));
end;

procedure TDLD2P3IndentTest.FixtureDeclDamagedMember;
begin
  Assert.IsTrue(FRec.Passed('fx-decl|DamagedMember'), FRec.Detail('fx-decl|DamagedMember'));
end;

procedure TDLD2P3IndentTest.FixtureDeclFreshMember;
begin
  Assert.IsTrue(FRec.Passed('fx-decl|FreshMember'), FRec.Detail('fx-decl|FreshMember'));
end;

procedure TDLD2P3IndentTest.FixtureIndentUnitLevelControl;
begin
  Assert.IsTrue(FRec.Passed('fx-indent|UnitLevelControl'), FRec.Detail('fx-indent|UnitLevelControl'));
end;

procedure TDLD2P3IndentTest.FixtureIndentTwoSpaceMember;
begin
  Assert.IsTrue(FRec.Passed('fx-indent|TwoSpaceMember'), FRec.Detail('fx-indent|TwoSpaceMember'));
end;

procedure TDLD2P3IndentTest.FixtureIndentDeepMember;
begin
  Assert.IsTrue(FRec.Passed('fx-indent|DeepMember'), FRec.Detail('fx-indent|DeepMember'));
end;

procedure TDLD2P3IndentTest.FixtureIndentTabMember;
begin
  Assert.IsTrue(FRec.Passed('fx-indent|TabMember'), FRec.Detail('fx-indent|TabMember'));
end;

procedure TDLD2P3IndentTest.FixtureIndentResidualMember;
begin
  Assert.IsTrue(FRec.Passed('fx-indent|ResidualMember'), FRec.Detail('fx-indent|ResidualMember'));
end;

procedure TDLD2P3IndentTest.FixtureIndentGappedMember;
begin
  Assert.IsTrue(FRec.Passed('fx-indent|GappedMember'), FRec.Detail('fx-indent|GappedMember'));
end;

procedure TDLD2P3IndentTest.FixtureIndentDamagedMember;
begin
  Assert.IsTrue(FRec.Passed('fx-indent|DamagedMember'), FRec.Detail('fx-indent|DamagedMember'));
end;

procedure TDLD2P3IndentTest.FixtureIndentFreshMember;
begin
  Assert.IsTrue(FRec.Passed('fx-indent|FreshMember'), FRec.Detail('fx-indent|FreshMember'));
end;

procedure TDLD2P3IndentTest.FixtureDiscResidual;
begin
  Assert.IsTrue(FRec.Passed('fx-disc|residual'), FRec.Detail('fx-disc|residual'));
end;

procedure TDLD2P3IndentTest.FixtureDiscGapped;
begin
  Assert.IsTrue(FRec.Passed('fx-disc|gapped'), FRec.Detail('fx-disc|gapped'));
end;

procedure TDLD2P3IndentTest.SweepUnitLevelControlC1Index;
begin
  Assert.IsTrue(FRec.Passed('sweep|UnitLevelControl|c1|index'), FRec.Detail('sweep|UnitLevelControl|c1|index'));
end;

procedure TDLD2P3IndentTest.SweepUnitLevelControlC1Document;
begin
  Assert.IsTrue(FRec.Passed('sweep|UnitLevelControl|c1|doc'), FRec.Detail('sweep|UnitLevelControl|c1|doc'));
end;

procedure TDLD2P3IndentTest.SweepUnitLevelControlC2Index;
begin
  Assert.IsTrue(FRec.Passed('sweep|UnitLevelControl|c2|index'), FRec.Detail('sweep|UnitLevelControl|c2|index'));
end;

procedure TDLD2P3IndentTest.SweepUnitLevelControlC2Document;
begin
  Assert.IsTrue(FRec.Passed('sweep|UnitLevelControl|c2|doc'), FRec.Detail('sweep|UnitLevelControl|c2|doc'));
end;

procedure TDLD2P3IndentTest.SweepUnitLevelControlC3Index;
begin
  Assert.IsTrue(FRec.Passed('sweep|UnitLevelControl|c3|index'), FRec.Detail('sweep|UnitLevelControl|c3|index'));
end;

procedure TDLD2P3IndentTest.SweepUnitLevelControlC3Document;
begin
  Assert.IsTrue(FRec.Passed('sweep|UnitLevelControl|c3|doc'), FRec.Detail('sweep|UnitLevelControl|c3|doc'));
end;

procedure TDLD2P3IndentTest.SweepTwoSpaceMemberC1Index;
begin
  Assert.IsTrue(FRec.Passed('sweep|TwoSpaceMember|c1|index'), FRec.Detail('sweep|TwoSpaceMember|c1|index'));
end;

procedure TDLD2P3IndentTest.SweepTwoSpaceMemberC1Document;
begin
  Assert.IsTrue(FRec.Passed('sweep|TwoSpaceMember|c1|doc'), FRec.Detail('sweep|TwoSpaceMember|c1|doc'));
end;

procedure TDLD2P3IndentTest.SweepTwoSpaceMemberC2Index;
begin
  Assert.IsTrue(FRec.Passed('sweep|TwoSpaceMember|c2|index'), FRec.Detail('sweep|TwoSpaceMember|c2|index'));
end;

procedure TDLD2P3IndentTest.SweepTwoSpaceMemberC2Document;
begin
  Assert.IsTrue(FRec.Passed('sweep|TwoSpaceMember|c2|doc'), FRec.Detail('sweep|TwoSpaceMember|c2|doc'));
end;

procedure TDLD2P3IndentTest.SweepTwoSpaceMemberC3Index;
begin
  Assert.IsTrue(FRec.Passed('sweep|TwoSpaceMember|c3|index'), FRec.Detail('sweep|TwoSpaceMember|c3|index'));
end;

procedure TDLD2P3IndentTest.SweepTwoSpaceMemberC3Document;
begin
  Assert.IsTrue(FRec.Passed('sweep|TwoSpaceMember|c3|doc'), FRec.Detail('sweep|TwoSpaceMember|c3|doc'));
end;

procedure TDLD2P3IndentTest.SweepDeepMemberC1Index;
begin
  Assert.IsTrue(FRec.Passed('sweep|DeepMember|c1|index'), FRec.Detail('sweep|DeepMember|c1|index'));
end;

procedure TDLD2P3IndentTest.SweepDeepMemberC1Document;
begin
  Assert.IsTrue(FRec.Passed('sweep|DeepMember|c1|doc'), FRec.Detail('sweep|DeepMember|c1|doc'));
end;

procedure TDLD2P3IndentTest.SweepDeepMemberC2Index;
begin
  Assert.IsTrue(FRec.Passed('sweep|DeepMember|c2|index'), FRec.Detail('sweep|DeepMember|c2|index'));
end;

procedure TDLD2P3IndentTest.SweepDeepMemberC2Document;
begin
  Assert.IsTrue(FRec.Passed('sweep|DeepMember|c2|doc'), FRec.Detail('sweep|DeepMember|c2|doc'));
end;

procedure TDLD2P3IndentTest.SweepDeepMemberC3Index;
begin
  Assert.IsTrue(FRec.Passed('sweep|DeepMember|c3|index'), FRec.Detail('sweep|DeepMember|c3|index'));
end;

procedure TDLD2P3IndentTest.SweepDeepMemberC3Document;
begin
  Assert.IsTrue(FRec.Passed('sweep|DeepMember|c3|doc'), FRec.Detail('sweep|DeepMember|c3|doc'));
end;

procedure TDLD2P3IndentTest.SweepTabMemberC1Index;
begin
  Assert.IsTrue(FRec.Passed('sweep|TabMember|c1|index'), FRec.Detail('sweep|TabMember|c1|index'));
end;

procedure TDLD2P3IndentTest.SweepTabMemberC1Document;
begin
  Assert.IsTrue(FRec.Passed('sweep|TabMember|c1|doc'), FRec.Detail('sweep|TabMember|c1|doc'));
end;

procedure TDLD2P3IndentTest.SweepTabMemberC2Index;
begin
  Assert.IsTrue(FRec.Passed('sweep|TabMember|c2|index'), FRec.Detail('sweep|TabMember|c2|index'));
end;

procedure TDLD2P3IndentTest.SweepTabMemberC2Document;
begin
  Assert.IsTrue(FRec.Passed('sweep|TabMember|c2|doc'), FRec.Detail('sweep|TabMember|c2|doc'));
end;

procedure TDLD2P3IndentTest.SweepTabMemberC3Index;
begin
  Assert.IsTrue(FRec.Passed('sweep|TabMember|c3|index'), FRec.Detail('sweep|TabMember|c3|index'));
end;

procedure TDLD2P3IndentTest.SweepTabMemberC3Document;
begin
  Assert.IsTrue(FRec.Passed('sweep|TabMember|c3|doc'), FRec.Detail('sweep|TabMember|c3|doc'));
end;

procedure TDLD2P3IndentTest.SweepResidualMemberC1Index;
begin
  Assert.IsTrue(FRec.Passed('sweep|ResidualMember|c1|index'), FRec.Detail('sweep|ResidualMember|c1|index'));
end;

procedure TDLD2P3IndentTest.SweepResidualMemberC1Document;
begin
  Assert.IsTrue(FRec.Passed('sweep|ResidualMember|c1|doc'), FRec.Detail('sweep|ResidualMember|c1|doc'));
end;

procedure TDLD2P3IndentTest.SweepResidualMemberC2Index;
begin
  Assert.IsTrue(FRec.Passed('sweep|ResidualMember|c2|index'), FRec.Detail('sweep|ResidualMember|c2|index'));
end;

procedure TDLD2P3IndentTest.SweepResidualMemberC2Document;
begin
  Assert.IsTrue(FRec.Passed('sweep|ResidualMember|c2|doc'), FRec.Detail('sweep|ResidualMember|c2|doc'));
end;

procedure TDLD2P3IndentTest.SweepResidualMemberC3Index;
begin
  Assert.IsTrue(FRec.Passed('sweep|ResidualMember|c3|index'), FRec.Detail('sweep|ResidualMember|c3|index'));
end;

procedure TDLD2P3IndentTest.SweepResidualMemberC3Document;
begin
  Assert.IsTrue(FRec.Passed('sweep|ResidualMember|c3|doc'), FRec.Detail('sweep|ResidualMember|c3|doc'));
end;

procedure TDLD2P3IndentTest.SweepGappedMemberC1Index;
begin
  Assert.IsTrue(FRec.Passed('sweep|GappedMember|c1|index'), FRec.Detail('sweep|GappedMember|c1|index'));
end;

procedure TDLD2P3IndentTest.SweepGappedMemberC1Document;
begin
  Assert.IsTrue(FRec.Passed('sweep|GappedMember|c1|doc'), FRec.Detail('sweep|GappedMember|c1|doc'));
end;

procedure TDLD2P3IndentTest.SweepGappedMemberC2Index;
begin
  Assert.IsTrue(FRec.Passed('sweep|GappedMember|c2|index'), FRec.Detail('sweep|GappedMember|c2|index'));
end;

procedure TDLD2P3IndentTest.SweepGappedMemberC2Document;
begin
  Assert.IsTrue(FRec.Passed('sweep|GappedMember|c2|doc'), FRec.Detail('sweep|GappedMember|c2|doc'));
end;

procedure TDLD2P3IndentTest.SweepGappedMemberC3Index;
begin
  Assert.IsTrue(FRec.Passed('sweep|GappedMember|c3|index'), FRec.Detail('sweep|GappedMember|c3|index'));
end;

procedure TDLD2P3IndentTest.SweepGappedMemberC3Document;
begin
  Assert.IsTrue(FRec.Passed('sweep|GappedMember|c3|doc'), FRec.Detail('sweep|GappedMember|c3|doc'));
end;

procedure TDLD2P3IndentTest.SweepDamagedMemberC1Index;
begin
  Assert.IsTrue(FRec.Passed('sweep|DamagedMember|c1|index'), FRec.Detail('sweep|DamagedMember|c1|index'));
end;

procedure TDLD2P3IndentTest.SweepDamagedMemberC1Document;
begin
  Assert.IsTrue(FRec.Passed('sweep|DamagedMember|c1|doc'), FRec.Detail('sweep|DamagedMember|c1|doc'));
end;

procedure TDLD2P3IndentTest.SweepDamagedMemberC2Index;
begin
  Assert.IsTrue(FRec.Passed('sweep|DamagedMember|c2|index'), FRec.Detail('sweep|DamagedMember|c2|index'));
end;

procedure TDLD2P3IndentTest.SweepDamagedMemberC2Document;
begin
  Assert.IsTrue(FRec.Passed('sweep|DamagedMember|c2|doc'), FRec.Detail('sweep|DamagedMember|c2|doc'));
end;

procedure TDLD2P3IndentTest.SweepDamagedMemberC3Index;
begin
  Assert.IsTrue(FRec.Passed('sweep|DamagedMember|c3|index'), FRec.Detail('sweep|DamagedMember|c3|index'));
end;

procedure TDLD2P3IndentTest.SweepDamagedMemberC3Document;
begin
  Assert.IsTrue(FRec.Passed('sweep|DamagedMember|c3|doc'), FRec.Detail('sweep|DamagedMember|c3|doc'));
end;

procedure TDLD2P3IndentTest.SweepFreshMemberC1Index;
begin
  Assert.IsTrue(FRec.Passed('sweep|FreshMember|c1|index'), FRec.Detail('sweep|FreshMember|c1|index'));
end;

procedure TDLD2P3IndentTest.SweepFreshMemberC1Document;
begin
  Assert.IsTrue(FRec.Passed('sweep|FreshMember|c1|doc'), FRec.Detail('sweep|FreshMember|c1|doc'));
end;

procedure TDLD2P3IndentTest.SweepFreshMemberC2Index;
begin
  Assert.IsTrue(FRec.Passed('sweep|FreshMember|c2|index'), FRec.Detail('sweep|FreshMember|c2|index'));
end;

procedure TDLD2P3IndentTest.SweepFreshMemberC2Document;
begin
  Assert.IsTrue(FRec.Passed('sweep|FreshMember|c2|doc'), FRec.Detail('sweep|FreshMember|c2|doc'));
end;

procedure TDLD2P3IndentTest.SweepFreshMemberC3Index;
begin
  Assert.IsTrue(FRec.Passed('sweep|FreshMember|c3|index'), FRec.Detail('sweep|FreshMember|c3|index'));
end;

procedure TDLD2P3IndentTest.SweepFreshMemberC3Document;
begin
  Assert.IsTrue(FRec.Passed('sweep|FreshMember|c3|doc'), FRec.Detail('sweep|FreshMember|c3|doc'));
end;

procedure TDLD2P3IndentTest.IndentWrittenUnitLevelControl;
begin
  Assert.IsTrue(FRec.Passed('indent-written|UnitLevelControl'), FRec.Detail('indent-written|UnitLevelControl'));
end;

procedure TDLD2P3IndentTest.IndentExactUnitLevelControl;
begin
  Assert.IsTrue(FRec.Passed('indent-exact|UnitLevelControl'), FRec.Detail('indent-exact|UnitLevelControl'));
end;

procedure TDLD2P3IndentTest.IndentWrittenTwoSpaceMember;
begin
  Assert.IsTrue(FRec.Passed('indent-written|TwoSpaceMember'), FRec.Detail('indent-written|TwoSpaceMember'));
end;

procedure TDLD2P3IndentTest.IndentExactTwoSpaceMember;
begin
  Assert.IsTrue(FRec.Passed('indent-exact|TwoSpaceMember'), FRec.Detail('indent-exact|TwoSpaceMember'));
end;

procedure TDLD2P3IndentTest.IndentWrittenDeepMember;
begin
  Assert.IsTrue(FRec.Passed('indent-written|DeepMember'), FRec.Detail('indent-written|DeepMember'));
end;

procedure TDLD2P3IndentTest.IndentExactDeepMember;
begin
  Assert.IsTrue(FRec.Passed('indent-exact|DeepMember'), FRec.Detail('indent-exact|DeepMember'));
end;

procedure TDLD2P3IndentTest.IndentWrittenTabMember;
begin
  Assert.IsTrue(FRec.Passed('indent-written|TabMember'), FRec.Detail('indent-written|TabMember'));
end;

procedure TDLD2P3IndentTest.IndentExactTabMember;
begin
  Assert.IsTrue(FRec.Passed('indent-exact|TabMember'), FRec.Detail('indent-exact|TabMember'));
end;

procedure TDLD2P3IndentTest.IndentWrittenResidualMember;
begin
  Assert.IsTrue(FRec.Passed('indent-written|ResidualMember'), FRec.Detail('indent-written|ResidualMember'));
end;

procedure TDLD2P3IndentTest.IndentExactResidualMember;
begin
  Assert.IsTrue(FRec.Passed('indent-exact|ResidualMember'), FRec.Detail('indent-exact|ResidualMember'));
end;

procedure TDLD2P3IndentTest.IndentWrittenGappedMember;
begin
  Assert.IsTrue(FRec.Passed('indent-written|GappedMember'), FRec.Detail('indent-written|GappedMember'));
end;

procedure TDLD2P3IndentTest.IndentExactGappedMember;
begin
  Assert.IsTrue(FRec.Passed('indent-exact|GappedMember'), FRec.Detail('indent-exact|GappedMember'));
end;

procedure TDLD2P3IndentTest.IndentWrittenDamagedMember;
begin
  Assert.IsTrue(FRec.Passed('indent-written|DamagedMember'), FRec.Detail('indent-written|DamagedMember'));
end;

procedure TDLD2P3IndentTest.IndentExactDamagedMember;
begin
  Assert.IsTrue(FRec.Passed('indent-exact|DamagedMember'), FRec.Detail('indent-exact|DamagedMember'));
end;

procedure TDLD2P3IndentTest.IndentWrittenFreshMember;
begin
  Assert.IsTrue(FRec.Passed('indent-written|FreshMember'), FRec.Detail('indent-written|FreshMember'));
end;

procedure TDLD2P3IndentTest.IndentExactFreshMember;
begin
  Assert.IsTrue(FRec.Passed('indent-exact|FreshMember'), FRec.Detail('indent-exact|FreshMember'));
end;

procedure TDLD2P3IndentTest.TabLiteral;
begin
  Assert.IsTrue(FRec.Passed('tab-literal'), FRec.Detail('tab-literal'));
end;

procedure TDLD2P3IndentTest.TabNotExpanded;
begin
  Assert.IsTrue(FRec.Passed('tab-notexpanded'), FRec.Detail('tab-notexpanded'));
end;

procedure TDLD2P3IndentTest.ControlColumnZero;
begin
  Assert.IsTrue(FRec.Passed('control-col0'), FRec.Detail('control-col0'));
end;

procedure TDLD2P3IndentTest.ControlSummarySurvived;
begin
  Assert.IsTrue(FRec.Passed('control-summary'), FRec.Detail('control-summary'));
end;

procedure TDLD2P3IndentTest.ResidualVerbatim;
begin
  Assert.IsTrue(FRec.Passed('residual-verbatim'), FRec.Detail('residual-verbatim'));
end;

procedure TDLD2P3IndentTest.ResidualNotDoubleIndented;
begin
  Assert.IsTrue(FRec.Passed('residual-notdouble'), FRec.Detail('residual-notdouble'));
end;

procedure TDLD2P3IndentTest.ResidualExactlyOnce;
begin
  Assert.IsTrue(FRec.Passed('residual-once'), FRec.Detail('residual-once'));
end;

procedure TDLD2P3IndentTest.ResidualSummary;
begin
  Assert.IsTrue(FRec.Passed('residual-summary'), FRec.Detail('residual-summary'));
end;

procedure TDLD2P3IndentTest.GappedReindented;
begin
  Assert.IsTrue(FRec.Passed('gapped-reindent'), FRec.Detail('gapped-reindent'));
end;

procedure TDLD2P3IndentTest.GappedBlankSurvives;
begin
  Assert.IsTrue(FRec.Passed('gapped-blank'), FRec.Detail('gapped-blank'));
end;

procedure TDLD2P3IndentTest.FreshBlockWritten;
begin
  Assert.IsTrue(FRec.Passed('fresh-block'), FRec.Detail('fresh-block'));
end;

procedure TDLD2P3IndentTest.FreshIndented;
begin
  Assert.IsTrue(FRec.Passed('fresh-indent'), FRec.Detail('fresh-indent'));
end;

procedure TDLD2P3IndentTest.PinActionUnitLevelControl;
begin
  Assert.IsTrue(FRec.Passed('pin-act|UnitLevelControl'), FRec.Detail('pin-act|UnitLevelControl'));
end;

procedure TDLD2P3IndentTest.FixedPointUnitLevelControl;
begin
  Assert.IsTrue(FRec.Passed('fixed-point|UnitLevelControl'), FRec.Detail('fixed-point|UnitLevelControl'));
end;

procedure TDLD2P3IndentTest.Cycle2NoEditUnitLevelControl;
begin
  Assert.IsTrue(FRec.Passed('c2-noedit|UnitLevelControl'), FRec.Detail('c2-noedit|UnitLevelControl'));
end;

procedure TDLD2P3IndentTest.Cycle3NoEditUnitLevelControl;
begin
  Assert.IsTrue(FRec.Passed('c3-noedit|UnitLevelControl'), FRec.Detail('c3-noedit|UnitLevelControl'));
end;

procedure TDLD2P3IndentTest.CalledFromWrittenUnitLevelControl;
begin
  Assert.IsTrue(FRec.Passed('calledfrom|UnitLevelControl'), FRec.Detail('calledfrom|UnitLevelControl'));
end;

procedure TDLD2P3IndentTest.PinActionTwoSpaceMember;
begin
  Assert.IsTrue(FRec.Passed('pin-act|TwoSpaceMember'), FRec.Detail('pin-act|TwoSpaceMember'));
end;

procedure TDLD2P3IndentTest.FixedPointTwoSpaceMember;
begin
  Assert.IsTrue(FRec.Passed('fixed-point|TwoSpaceMember'), FRec.Detail('fixed-point|TwoSpaceMember'));
end;

procedure TDLD2P3IndentTest.Cycle2NoEditTwoSpaceMember;
begin
  Assert.IsTrue(FRec.Passed('c2-noedit|TwoSpaceMember'), FRec.Detail('c2-noedit|TwoSpaceMember'));
end;

procedure TDLD2P3IndentTest.Cycle3NoEditTwoSpaceMember;
begin
  Assert.IsTrue(FRec.Passed('c3-noedit|TwoSpaceMember'), FRec.Detail('c3-noedit|TwoSpaceMember'));
end;

procedure TDLD2P3IndentTest.CalledFromWrittenTwoSpaceMember;
begin
  Assert.IsTrue(FRec.Passed('calledfrom|TwoSpaceMember'), FRec.Detail('calledfrom|TwoSpaceMember'));
end;

procedure TDLD2P3IndentTest.PinActionDeepMember;
begin
  Assert.IsTrue(FRec.Passed('pin-act|DeepMember'), FRec.Detail('pin-act|DeepMember'));
end;

procedure TDLD2P3IndentTest.FixedPointDeepMember;
begin
  Assert.IsTrue(FRec.Passed('fixed-point|DeepMember'), FRec.Detail('fixed-point|DeepMember'));
end;

procedure TDLD2P3IndentTest.Cycle2NoEditDeepMember;
begin
  Assert.IsTrue(FRec.Passed('c2-noedit|DeepMember'), FRec.Detail('c2-noedit|DeepMember'));
end;

procedure TDLD2P3IndentTest.Cycle3NoEditDeepMember;
begin
  Assert.IsTrue(FRec.Passed('c3-noedit|DeepMember'), FRec.Detail('c3-noedit|DeepMember'));
end;

procedure TDLD2P3IndentTest.CalledFromWrittenDeepMember;
begin
  Assert.IsTrue(FRec.Passed('calledfrom|DeepMember'), FRec.Detail('calledfrom|DeepMember'));
end;

procedure TDLD2P3IndentTest.PinActionTabMember;
begin
  Assert.IsTrue(FRec.Passed('pin-act|TabMember'), FRec.Detail('pin-act|TabMember'));
end;

procedure TDLD2P3IndentTest.FixedPointTabMember;
begin
  Assert.IsTrue(FRec.Passed('fixed-point|TabMember'), FRec.Detail('fixed-point|TabMember'));
end;

procedure TDLD2P3IndentTest.Cycle2NoEditTabMember;
begin
  Assert.IsTrue(FRec.Passed('c2-noedit|TabMember'), FRec.Detail('c2-noedit|TabMember'));
end;

procedure TDLD2P3IndentTest.Cycle3NoEditTabMember;
begin
  Assert.IsTrue(FRec.Passed('c3-noedit|TabMember'), FRec.Detail('c3-noedit|TabMember'));
end;

procedure TDLD2P3IndentTest.CalledFromWrittenTabMember;
begin
  Assert.IsTrue(FRec.Passed('calledfrom|TabMember'), FRec.Detail('calledfrom|TabMember'));
end;

procedure TDLD2P3IndentTest.PinActionResidualMember;
begin
  Assert.IsTrue(FRec.Passed('pin-act|ResidualMember'), FRec.Detail('pin-act|ResidualMember'));
end;

procedure TDLD2P3IndentTest.FixedPointResidualMember;
begin
  Assert.IsTrue(FRec.Passed('fixed-point|ResidualMember'), FRec.Detail('fixed-point|ResidualMember'));
end;

procedure TDLD2P3IndentTest.Cycle2NoEditResidualMember;
begin
  Assert.IsTrue(FRec.Passed('c2-noedit|ResidualMember'), FRec.Detail('c2-noedit|ResidualMember'));
end;

procedure TDLD2P3IndentTest.Cycle3NoEditResidualMember;
begin
  Assert.IsTrue(FRec.Passed('c3-noedit|ResidualMember'), FRec.Detail('c3-noedit|ResidualMember'));
end;

procedure TDLD2P3IndentTest.CalledFromWrittenResidualMember;
begin
  Assert.IsTrue(FRec.Passed('calledfrom|ResidualMember'), FRec.Detail('calledfrom|ResidualMember'));
end;

procedure TDLD2P3IndentTest.PinActionGappedMember;
begin
  Assert.IsTrue(FRec.Passed('pin-act|GappedMember'), FRec.Detail('pin-act|GappedMember'));
end;

procedure TDLD2P3IndentTest.FixedPointGappedMember;
begin
  Assert.IsTrue(FRec.Passed('fixed-point|GappedMember'), FRec.Detail('fixed-point|GappedMember'));
end;

procedure TDLD2P3IndentTest.Cycle2NoEditGappedMember;
begin
  Assert.IsTrue(FRec.Passed('c2-noedit|GappedMember'), FRec.Detail('c2-noedit|GappedMember'));
end;

procedure TDLD2P3IndentTest.Cycle3NoEditGappedMember;
begin
  Assert.IsTrue(FRec.Passed('c3-noedit|GappedMember'), FRec.Detail('c3-noedit|GappedMember'));
end;

procedure TDLD2P3IndentTest.CalledFromWrittenGappedMember;
begin
  Assert.IsTrue(FRec.Passed('calledfrom|GappedMember'), FRec.Detail('calledfrom|GappedMember'));
end;

procedure TDLD2P3IndentTest.PinActionDamagedMember;
begin
  Assert.IsTrue(FRec.Passed('pin-act|DamagedMember'), FRec.Detail('pin-act|DamagedMember'));
end;

procedure TDLD2P3IndentTest.FixedPointDamagedMember;
begin
  Assert.IsTrue(FRec.Passed('fixed-point|DamagedMember'), FRec.Detail('fixed-point|DamagedMember'));
end;

procedure TDLD2P3IndentTest.Cycle2NoEditDamagedMember;
begin
  Assert.IsTrue(FRec.Passed('c2-noedit|DamagedMember'), FRec.Detail('c2-noedit|DamagedMember'));
end;

procedure TDLD2P3IndentTest.Cycle3NoEditDamagedMember;
begin
  Assert.IsTrue(FRec.Passed('c3-noedit|DamagedMember'), FRec.Detail('c3-noedit|DamagedMember'));
end;

procedure TDLD2P3IndentTest.CalledFromWrittenDamagedMember;
begin
  Assert.IsTrue(FRec.Passed('calledfrom|DamagedMember'), FRec.Detail('calledfrom|DamagedMember'));
end;

procedure TDLD2P3IndentTest.PinActionFreshMember;
begin
  Assert.IsTrue(FRec.Passed('pin-act|FreshMember'), FRec.Detail('pin-act|FreshMember'));
end;

procedure TDLD2P3IndentTest.FixedPointFreshMember;
begin
  Assert.IsTrue(FRec.Passed('fixed-point|FreshMember'), FRec.Detail('fixed-point|FreshMember'));
end;

procedure TDLD2P3IndentTest.Cycle2NoEditFreshMember;
begin
  Assert.IsTrue(FRec.Passed('c2-noedit|FreshMember'), FRec.Detail('c2-noedit|FreshMember'));
end;

procedure TDLD2P3IndentTest.Cycle3NoEditFreshMember;
begin
  Assert.IsTrue(FRec.Passed('c3-noedit|FreshMember'), FRec.Detail('c3-noedit|FreshMember'));
end;

procedure TDLD2P3IndentTest.CalledFromWrittenFreshMember;
begin
  Assert.IsTrue(FRec.Passed('calledfrom|FreshMember'), FRec.Detail('calledfrom|FreshMember'));
end;

procedure TDLD2P3IndentTest.DamageSetupLocated;
begin
  Assert.IsTrue(FRec.Passed('damage-setup-located'), FRec.Detail('damage-setup-located'));
end;

procedure TDLD2P3IndentTest.DamageSetupFlattened;
begin
  Assert.IsTrue(FRec.Passed('damage-setup-flattened'), FRec.Detail('damage-setup-flattened'));
end;

procedure TDLD2P3IndentTest.DamageRepairIndex;
begin
  Assert.IsTrue(FRec.Passed('damage-repair-index'), FRec.Detail('damage-repair-index'));
end;

procedure TDLD2P3IndentTest.DamageRepairExit;
begin
  Assert.IsTrue(FRec.Passed('damage-repair-exit'), FRec.Detail('damage-repair-exit'));
end;

procedure TDLD2P3IndentTest.DamageRepairEmitsEdit;
begin
  Assert.IsTrue(FRec.Passed('damage-repair-edit'), FRec.Detail('damage-repair-edit'));
end;

procedure TDLD2P3IndentTest.DamageRepairIdentical;
begin
  Assert.IsTrue(FRec.Passed('damage-repair-identical'), FRec.Detail('damage-repair-identical'));
end;

procedure TDLD2P3IndentTest.DamageConvergesIndex;
begin
  Assert.IsTrue(FRec.Passed('damage-conv-index'), FRec.Detail('damage-conv-index'));
end;

procedure TDLD2P3IndentTest.DamageConvergesExit;
begin
  Assert.IsTrue(FRec.Passed('damage-conv-exit'), FRec.Detail('damage-conv-exit'));
end;

procedure TDLD2P3IndentTest.DamageConvergesNoEdit;
begin
  Assert.IsTrue(FRec.Passed('damage-conv-noedit'), FRec.Detail('damage-conv-noedit'));
end;

procedure TDLD2P3IndentTest.DamageConvergesUnchanged;
begin
  Assert.IsTrue(FRec.Passed('damage-conv-unchanged'), FRec.Detail('damage-conv-unchanged'));
end;

procedure TDLD2P3IndentTest.StripUnitLevelControlIndex;
begin
  Assert.IsTrue(FRec.Passed('strip|UnitLevelControl|index'), FRec.Detail('strip|UnitLevelControl|index'));
end;

procedure TDLD2P3IndentTest.StripUnitLevelControlExit;
begin
  Assert.IsTrue(FRec.Passed('strip|UnitLevelControl|exit'), FRec.Detail('strip|UnitLevelControl|exit'));
end;

procedure TDLD2P3IndentTest.StripUnitLevelControlNoResidue;
begin
  Assert.IsTrue(FRec.Passed('strip|UnitLevelControl|residue'), FRec.Detail('strip|UnitLevelControl|residue'));
end;

procedure TDLD2P3IndentTest.StripUnitLevelControlNoRemarks;
begin
  Assert.IsTrue(FRec.Passed('strip|UnitLevelControl|remarks'), FRec.Detail('strip|UnitLevelControl|remarks'));
end;

procedure TDLD2P3IndentTest.StripTwoSpaceMemberIndex;
begin
  Assert.IsTrue(FRec.Passed('strip|TwoSpaceMember|index'), FRec.Detail('strip|TwoSpaceMember|index'));
end;

procedure TDLD2P3IndentTest.StripTwoSpaceMemberExit;
begin
  Assert.IsTrue(FRec.Passed('strip|TwoSpaceMember|exit'), FRec.Detail('strip|TwoSpaceMember|exit'));
end;

procedure TDLD2P3IndentTest.StripTwoSpaceMemberNoResidue;
begin
  Assert.IsTrue(FRec.Passed('strip|TwoSpaceMember|residue'), FRec.Detail('strip|TwoSpaceMember|residue'));
end;

procedure TDLD2P3IndentTest.StripTwoSpaceMemberNoRemarks;
begin
  Assert.IsTrue(FRec.Passed('strip|TwoSpaceMember|remarks'), FRec.Detail('strip|TwoSpaceMember|remarks'));
end;

procedure TDLD2P3IndentTest.StripDeepMemberIndex;
begin
  Assert.IsTrue(FRec.Passed('strip|DeepMember|index'), FRec.Detail('strip|DeepMember|index'));
end;

procedure TDLD2P3IndentTest.StripDeepMemberExit;
begin
  Assert.IsTrue(FRec.Passed('strip|DeepMember|exit'), FRec.Detail('strip|DeepMember|exit'));
end;

procedure TDLD2P3IndentTest.StripDeepMemberNoResidue;
begin
  Assert.IsTrue(FRec.Passed('strip|DeepMember|residue'), FRec.Detail('strip|DeepMember|residue'));
end;

procedure TDLD2P3IndentTest.StripDeepMemberNoRemarks;
begin
  Assert.IsTrue(FRec.Passed('strip|DeepMember|remarks'), FRec.Detail('strip|DeepMember|remarks'));
end;

procedure TDLD2P3IndentTest.StripTabMemberIndex;
begin
  Assert.IsTrue(FRec.Passed('strip|TabMember|index'), FRec.Detail('strip|TabMember|index'));
end;

procedure TDLD2P3IndentTest.StripTabMemberExit;
begin
  Assert.IsTrue(FRec.Passed('strip|TabMember|exit'), FRec.Detail('strip|TabMember|exit'));
end;

procedure TDLD2P3IndentTest.StripTabMemberNoResidue;
begin
  Assert.IsTrue(FRec.Passed('strip|TabMember|residue'), FRec.Detail('strip|TabMember|residue'));
end;

procedure TDLD2P3IndentTest.StripTabMemberNoRemarks;
begin
  Assert.IsTrue(FRec.Passed('strip|TabMember|remarks'), FRec.Detail('strip|TabMember|remarks'));
end;

procedure TDLD2P3IndentTest.StripResidualMemberIndex;
begin
  Assert.IsTrue(FRec.Passed('strip|ResidualMember|index'), FRec.Detail('strip|ResidualMember|index'));
end;

procedure TDLD2P3IndentTest.StripResidualMemberExit;
begin
  Assert.IsTrue(FRec.Passed('strip|ResidualMember|exit'), FRec.Detail('strip|ResidualMember|exit'));
end;

procedure TDLD2P3IndentTest.StripResidualMemberNoResidue;
begin
  Assert.IsTrue(FRec.Passed('strip|ResidualMember|residue'), FRec.Detail('strip|ResidualMember|residue'));
end;

procedure TDLD2P3IndentTest.StripResidualMemberNoRemarks;
begin
  Assert.IsTrue(FRec.Passed('strip|ResidualMember|remarks'), FRec.Detail('strip|ResidualMember|remarks'));
end;

procedure TDLD2P3IndentTest.StripGappedMemberIndex;
begin
  Assert.IsTrue(FRec.Passed('strip|GappedMember|index'), FRec.Detail('strip|GappedMember|index'));
end;

procedure TDLD2P3IndentTest.StripGappedMemberExit;
begin
  Assert.IsTrue(FRec.Passed('strip|GappedMember|exit'), FRec.Detail('strip|GappedMember|exit'));
end;

procedure TDLD2P3IndentTest.StripGappedMemberNoResidue;
begin
  Assert.IsTrue(FRec.Passed('strip|GappedMember|residue'), FRec.Detail('strip|GappedMember|residue'));
end;

procedure TDLD2P3IndentTest.StripGappedMemberNoRemarks;
begin
  Assert.IsTrue(FRec.Passed('strip|GappedMember|remarks'), FRec.Detail('strip|GappedMember|remarks'));
end;

procedure TDLD2P3IndentTest.StripFreshMemberIndex;
begin
  Assert.IsTrue(FRec.Passed('strip|FreshMember|index'), FRec.Detail('strip|FreshMember|index'));
end;

procedure TDLD2P3IndentTest.StripFreshMemberExit;
begin
  Assert.IsTrue(FRec.Passed('strip|FreshMember|exit'), FRec.Detail('strip|FreshMember|exit'));
end;

procedure TDLD2P3IndentTest.StripFreshMemberNoResidue;
begin
  Assert.IsTrue(FRec.Passed('strip|FreshMember|residue'), FRec.Detail('strip|FreshMember|residue'));
end;

procedure TDLD2P3IndentTest.StripFreshMemberNoRemarks;
begin
  Assert.IsTrue(FRec.Passed('strip|FreshMember|remarks'), FRec.Detail('strip|FreshMember|remarks'));
end;

procedure TDLD2P3IndentTest.StripFreshGone;
begin
  Assert.IsTrue(FRec.Passed('strip-fresh-gone'), FRec.Detail('strip-fresh-gone'));
end;

procedure TDLD2P3IndentTest.StripPristineUnitLevelControl;
begin
  Assert.IsTrue(FRec.Passed('strip-pristine|UnitLevelControl'), FRec.Detail('strip-pristine|UnitLevelControl'));
end;

procedure TDLD2P3IndentTest.StripPristineTwoSpaceMember;
begin
  Assert.IsTrue(FRec.Passed('strip-pristine|TwoSpaceMember'), FRec.Detail('strip-pristine|TwoSpaceMember'));
end;

procedure TDLD2P3IndentTest.StripPristineDeepMember;
begin
  Assert.IsTrue(FRec.Passed('strip-pristine|DeepMember'), FRec.Detail('strip-pristine|DeepMember'));
end;

procedure TDLD2P3IndentTest.StripPristineTabMember;
begin
  Assert.IsTrue(FRec.Passed('strip-pristine|TabMember'), FRec.Detail('strip-pristine|TabMember'));
end;

procedure TDLD2P3IndentTest.StripResidualBack;
begin
  Assert.IsTrue(FRec.Passed('strip-residual'), FRec.Detail('strip-residual'));
end;

procedure TDLD2P3IndentTest.StripGappedPinned;
begin
  Assert.IsTrue(FRec.Passed('strip-gapped-pinned'), FRec.Detail('strip-gapped-pinned'));
end;

procedure TDLD2P3IndentTest.AsciiUnitLevelControl;
begin
  Assert.IsTrue(FRec.Passed('ascii|UnitLevelControl'), FRec.Detail('ascii|UnitLevelControl'));
end;

procedure TDLD2P3IndentTest.AsciiTwoSpaceMember;
begin
  Assert.IsTrue(FRec.Passed('ascii|TwoSpaceMember'), FRec.Detail('ascii|TwoSpaceMember'));
end;

procedure TDLD2P3IndentTest.AsciiDeepMember;
begin
  Assert.IsTrue(FRec.Passed('ascii|DeepMember'), FRec.Detail('ascii|DeepMember'));
end;

procedure TDLD2P3IndentTest.AsciiTabMember;
begin
  Assert.IsTrue(FRec.Passed('ascii|TabMember'), FRec.Detail('ascii|TabMember'));
end;

procedure TDLD2P3IndentTest.AsciiResidualMember;
begin
  Assert.IsTrue(FRec.Passed('ascii|ResidualMember'), FRec.Detail('ascii|ResidualMember'));
end;

procedure TDLD2P3IndentTest.AsciiGappedMember;
begin
  Assert.IsTrue(FRec.Passed('ascii|GappedMember'), FRec.Detail('ascii|GappedMember'));
end;

procedure TDLD2P3IndentTest.AsciiDamagedMember;
begin
  Assert.IsTrue(FRec.Passed('ascii|DamagedMember'), FRec.Detail('ascii|DamagedMember'));
end;

procedure TDLD2P3IndentTest.AsciiFreshMember;
begin
  Assert.IsTrue(FRec.Passed('ascii|FreshMember'), FRec.Detail('ascii|FreshMember'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2P3IndentTest);

end.
