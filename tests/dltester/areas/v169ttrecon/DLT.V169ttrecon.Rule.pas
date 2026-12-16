unit DLT.V169ttrecon.Rule;

/// <summary>1.69 TT-RECON-ENG: the pure reconcile rule (DRagLint.FieldRepo.Reconcile) on hand-made facts -- spec
/// SPEC-TT-RECON section 4 and the rule table R1-R9 of section 7, the normalisation of 3.5, the FIELD_PROPS merge, the
/// grid facts, the picks file and the line diff.</summary>
/// <remarks>White-box, in-process, no files. Each rule test asserts the status AND the preselect; P1 / P2 are the
/// positive controls of the spec (zero disagreement gives no conflict / tie; R1 with the rule inverted -- the minority
/// preselected -- would fail the R1 test). Category v169ttrecon.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.FieldRepo.Reconcile;

type
  /// <summary>The rule table on facts, no DFM.</summary>
  [TestFixture]
  [Category('v169ttrecon')]
  TDLV169TtReconRuleTest = class
  strict private
    FFacts: TArray<TRcFact>;
    FCurrent: string;     // the current value every row gets ('' = empty)
    procedure Add(const pField, pProp, pValue, pDfm: string; pGrid: Boolean = False);
    procedure Present(const pField, pDfm: string);
    function Rows(pAbsent: Boolean = False): TArray<TRcRow>;
    class function RowOf(const pRows: TArray<TRcRow>; const pField, pProp: string): TRcRow; static;
  public
    /// <summary>Starts every test with no facts and an empty repository.</summary>
    [Setup] procedure Setup;
    /// <summary>R1: "Alpha" x2, "Alfa" x1 -> conflict, preselect Alpha, why majority 2 of 3.</summary>
    [Test] procedure R1_MajorityPreselected;
    /// <summary>R2: "Beta" x1, "Bee" x1 -> tie, no preselect.</summary>
    [Test] procedure R2_TieUnselected;
    /// <summary>R3: "C" (= field name) x3, "Cee" x1 -> conflict, preselect Cee.</summary>
    [Test] procedure R3_FieldNameCaptionRanksLast;
    /// <summary>R4: only "D" (= field name): repository empty -> fill with D; repository "Dee" -> drift, no preselect.</summary>
    [Test] procedure R4_FieldNameOnlyFillsAnEmptyCaption;
    /// <summary>R5: Precision 2 in one of three forms -> fill, silent 2; --absent-votes -> conflict, the default wins.</summary>
    [Test] procedure R5_SilentAndAbsentVotes;
    /// <summary>R6: ReadOnly in one form, Required in another -> two fill rows, no conflict.</summary>
    [Test] procedure R6_PresenceOnlyIsTwoFills;
    /// <summary>R7: Tag 1 / Tag 2 -> form-local, never preselected.</summary>
    [Test] procedure R7_TagIsFormLocal;
    /// <summary>R8: bodies equal after line-end / trailing-blank normalisation -> one alternative, identical.</summary>
    [Test] procedure R8_IdenticalBodies;
    /// <summary>R9: bodies differ -> tie, each alternative but the reference has a line diff.</summary>
    [Test] procedure R9_BodiesDifferWithDiff;
    /// <summary>R12 (rule half): STRING_SIZE 20 against 30 -> schema-drift, never preselected; against no repository size -> agree.</summary>
    [Test] procedure R12_StringSizeIsSchemaDrift;
    /// <summary>P1: zero disagreement -> no conflict and no tie (agree when the repository has the value).</summary>
    [Test] procedure P1_NoDisagreementNoConflict;
    /// <summary>Votes are distinct sources: the same source stating a value twice is one vote.</summary>
    [Test] procedure V1_OneVotePerSource;
    /// <summary>3.5: 100.000 = 100, True = true, quoted 'x' = x; a DisplayFormat is compared as text (0.00 <> 0.0).</summary>
    [Test] procedure N1_Normalisation;
    /// <summary>FIELD_PROPS: a property is set, replaced or removed and the lines stay sorted.</summary>
    [Test] procedure M1_MergeFieldProp;
    /// <summary>Grid Properties.* text: DisplayFormat / EditMask / Alignment.Horz become row facts.</summary>
    [Test] procedure G1_GridFacts;
    /// <summary>Picks file: id, =value, keep, preselect; no plan line / no TAB / a key twice raise ERcPickError.</summary>
    [Test] procedure K1_PicksFile;
    /// <summary>Line diff: equal texts give ''; a changed line is - then +.</summary>
    [Test] procedure D1_LineDiff;
    /// <summary>The plan hash changes with a vote and does not depend on the listing filter.</summary>
    [Test] procedure H1_PlanHash;
  end;

implementation

uses
  System.SysUtils;

const
  T = 'T';
  DL = 'DISPLAY_LABEL';
  F1 = 'C:\x\uF1.dfm';  // dl:ok hardcoded-absolute-path@436b -- REVIEWED 2026-12-15 v169 INT-ROLL6: a synthetic path compared as text, never opened
  F2 = 'C:\x\uF2.dfm';  // dl:ok hardcoded-absolute-path@c178 -- REVIEWED 2026-12-15 v169 INT-ROLL6: a synthetic path compared as text, never opened
  F3 = 'C:\x\uF3.dfm';  // dl:ok hardcoded-absolute-path@d853 -- REVIEWED 2026-12-15 v169 INT-ROLL6: a synthetic path compared as text, never opened

procedure TDLV169TtReconRuleTest.Setup;
begin
  FFacts := nil;
  FCurrent := '';
end;

procedure TDLV169TtReconRuleTest.Add(const pField, pProp, pValue, pDfm: string; pGrid: Boolean);
var
  VFact: TRcFact;
begin
  VFact := Default(TRcFact);
  VFact.TableName := T;
  VFact.FieldName := pField;
  VFact.Prop := pProp;
  VFact.Value := pValue;
  VFact.Source.Kind := if pGrid then rskGrid else rskDataset;
  VFact.Source.Dfm := pDfm;
  VFact.Source.Owner := if pGrid then 'View1' else 'tbl';
  VFact.Source.Component := (if pGrid then 'col' else 'tbl') + pField;
  FFacts := FFacts + [VFact];
end;

procedure TDLV169TtReconRuleTest.Present(const pField, pDfm: string);
begin
  Add(pField, RC_PRESENT, '1', pDfm);
end;

function TDLV169TtReconRuleTest.Rows(pAbsent: Boolean): TArray<TRcRow>;
var
  VOptions: TRcOptions;
  VCurrent: string;
begin
  VOptions.AbsentVotes := pAbsent;
  VCurrent := FCurrent;
  Result := RcBuildRows(FFacts,
    function(const pTable, pField, pProp: string): TRcCurrent
    begin
      Result := Default(TRcCurrent);
      Result.HasRow := True;
      Result.Value := VCurrent;
    end,
    VOptions,
    function(pField, pValue: string): Boolean
    begin
      Result := SameText(Trim(pField), Trim(pValue));
    end);
end;

class function TDLV169TtReconRuleTest.RowOf(const pRows: TArray<TRcRow>; const pField, pProp: string): TRcRow;
var
  VRow: TRcRow;
begin
  for VRow in pRows do
    if SameText(VRow.FieldName, pField) and SameText(VRow.Prop, pProp) then
      Exit(VRow);
  Assert.Fail(Format('no row %s.%s among %d rows', [pField, pProp, Length(pRows)]));
  Result := Default(TRcRow);
end;

procedure TDLV169TtReconRuleTest.R1_MajorityPreselected;
var
  VRow: TRcRow;
begin
  Add('A', DL, 'Alpha', F1);
  Add('A', DL, 'Alpha', F2);
  Add('A', DL, 'Alfa', F3);
  VRow := RowOf(Rows, 'A', DL);
  Assert.AreEqual('conflict', RcStatusName(VRow.Status));
  Assert.AreEqual('Alpha', VRow.Preselect);
  Assert.AreEqual('majority 2 of 3', VRow.Why);
  Assert.AreEqual<Integer>(2, Length(VRow.Alternatives));
  Assert.AreEqual<Integer>(2, VRow.Alternatives[0].Votes, 'sorted by votes: Alpha first');
end;

procedure TDLV169TtReconRuleTest.R2_TieUnselected;
var
  VRow: TRcRow;
begin
  Add('B', DL, 'Beta', F1);
  Add('B', DL, 'Bee', F2);
  VRow := RowOf(Rows, 'B', DL);
  Assert.AreEqual('tie', RcStatusName(VRow.Status));
  Assert.AreEqual<Integer>(0, VRow.PreselectId);
  Assert.AreEqual('Bee', VRow.Alternatives[0].Value, 'a tie sorts by value');
end;

procedure TDLV169TtReconRuleTest.R3_FieldNameCaptionRanksLast;
var
  VRow: TRcRow;
begin
  Add('C', DL, 'C', F1);
  Add('C', DL, 'C', F2);
  Add('C', DL, 'C', F3);
  Add('C', DL, 'Cee', F1, True);
  VRow := RowOf(Rows, 'C', DL);
  Assert.AreEqual('conflict', RcStatusName(VRow.Status));
  Assert.AreEqual('Cee', VRow.Preselect);
  Assert.IsTrue(VRow.Alternatives[0].IsFieldName, 'C (3 votes) is listed first and flagged as the field name');
  Assert.AreEqual<Integer>(3, VRow.Alternatives[0].Votes);  // dl:ok magic-literal@434e -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
end;

procedure TDLV169TtReconRuleTest.R4_FieldNameOnlyFillsAnEmptyCaption;
var
  VRow: TRcRow;
begin
  Add('D', DL, 'D', F1);
  Add('D', DL, 'D', F2);
  VRow := RowOf(Rows, 'D', DL);
  Assert.AreEqual('fill', RcStatusName(VRow.Status));
  Assert.AreEqual('D', VRow.Preselect);
  FCurrent := 'Dee';
  VRow := RowOf(Rows, 'D', DL);
  Assert.AreEqual('drift', RcStatusName(VRow.Status));
  Assert.AreEqual<Integer>(0, VRow.PreselectId, 'the field name never overwrites a caption');
end;

procedure TDLV169TtReconRuleTest.R5_SilentAndAbsentVotes;
var
  VRow: TRcRow;
begin
  Present('E', F1);
  Present('E', F2);
  Present('E', F3);
  Add('E', RC_FIELD_PROPS_PREFIX + 'Precision', '2', F1);
  VRow := RowOf(Rows, 'E', RC_FIELD_PROPS_PREFIX + 'Precision');
  Assert.AreEqual('fill', RcStatusName(VRow.Status));
  Assert.AreEqual<Integer>(2, VRow.Silent);
  Assert.AreEqual('2', VRow.Preselect);
  VRow := RowOf(Rows(True), 'E', RC_FIELD_PROPS_PREFIX + 'Precision');
  Assert.AreEqual('conflict', RcStatusName(VRow.Status));
  Assert.IsTrue(VRow.Alternatives[0].IsDefault, 'the class default leads with 2 votes');
  Assert.AreEqual<Integer>(VRow.Alternatives[0].Id, VRow.PreselectId, 'the default is preselected');
end;

procedure TDLV169TtReconRuleTest.R6_PresenceOnlyIsTwoFills;
var
  VRows: TArray<TRcRow>;
begin
  Present('F', F1);
  Present('F', F2);
  Add('F', RC_FIELD_PROPS_PREFIX + 'ReadOnly', 'True', F1);
  Add('F', RC_FIELD_PROPS_PREFIX + 'Required', 'True', F2);
  VRows := Rows;
  Assert.AreEqual<Integer>(2, Length(VRows));
  Assert.AreEqual('fill', RcStatusName(RowOf(VRows, 'F', RC_FIELD_PROPS_PREFIX + 'ReadOnly').Status));
  Assert.AreEqual('fill', RcStatusName(RowOf(VRows, 'F', RC_FIELD_PROPS_PREFIX + 'Required').Status));
end;

procedure TDLV169TtReconRuleTest.R7_TagIsFormLocal;
var
  VRow: TRcRow;
begin
  Add('G', RC_FIELD_PROPS_PREFIX + 'Tag', '1', F1);
  Add('G', RC_FIELD_PROPS_PREFIX + 'Tag', '1', F3);
  Add('G', RC_FIELD_PROPS_PREFIX + 'Tag', '2', F2);
  VRow := RowOf(Rows, 'G', RC_FIELD_PROPS_PREFIX + 'Tag');
  Assert.AreEqual('formLocal', RcStatusName(VRow.Status));
  Assert.AreEqual<Integer>(0, VRow.PreselectId, 'a majority does not preselect a form-local property');
end;

procedure TDLV169TtReconRuleTest.R8_IdenticalBodies;
var
  VRow: TRcRow;
begin
  Add('H', 'ONGETTEXT_BODY', 'Text := {{H}}.AsString;'#13#10, F1);
  Add('H', 'ONGETTEXT_BODY', 'Text := {{H}}.AsString;  '#10, F2);
  VRow := RowOf(Rows, 'H', 'ONGETTEXT_BODY');
  Assert.AreEqual<Integer>(1, Length(VRow.Alternatives));
  Assert.IsTrue(VRow.Identical);
  Assert.AreEqual<Integer>(2, VRow.Alternatives[0].Votes);
end;

procedure TDLV169TtReconRuleTest.R9_BodiesDifferWithDiff;
var
  VRow: TRcRow;
begin
  Add('J', 'ONGETTEXT_BODY', 'Text := {{J}}.AsString;', F1);
  Add('J', 'ONGETTEXT_BODY', 'Text := ''J'' + {{J}}.AsString;', F3);
  VRow := RowOf(Rows, 'J', 'ONGETTEXT_BODY');
  Assert.AreEqual('tie', RcStatusName(VRow.Status));
  Assert.IsFalse(VRow.Identical);
  Assert.AreEqual('', VRow.Alternatives[0].Diff, 'the reference (first alternative) has no diff');
  Assert.AreEqual('- Text := ''J'' + {{J}}.AsString;'#10'+ Text := {{J}}.AsString;', VRow.Alternatives[1].Diff);
end;

procedure TDLV169TtReconRuleTest.R12_StringSizeIsSchemaDrift;
var
  VRow: TRcRow;
begin
  FCurrent := '30';
  Add('H', 'STRING_SIZE', '20', F1);
  Add('H', 'STRING_SIZE', '20', F2);
  VRow := RowOf(Rows, 'H', 'STRING_SIZE');
  Assert.AreEqual('schemaDrift', RcStatusName(VRow.Status));
  Assert.AreEqual<Integer>(0, VRow.PreselectId);
  FCurrent := '';
  Assert.AreEqual('agree', RcStatusName(RowOf(Rows, 'H', 'STRING_SIZE').Status), 'no repository size: nothing drifts');
end;

procedure TDLV169TtReconRuleTest.P1_NoDisagreementNoConflict;
var
  VRow: TRcRow;
begin
  Add('A', DL, 'Alpha', F1);
  Add('A', DL, 'Alpha', F2);
  Add('A', 'DISPLAY_WIDTH', '10', F1);
  for VRow in Rows do
    Assert.IsFalse(VRow.Status in [rcsConflict, rcsTie], VRow.Key + ' ' + RcStatusName(VRow.Status));
  FCurrent := 'Alpha';
  Assert.AreEqual('agree', RcStatusName(RowOf(Rows, 'A', DL).Status));
end;

procedure TDLV169TtReconRuleTest.V1_OneVotePerSource;
var
  VRow: TRcRow;
begin
  Add('A', DL, 'Alpha', F1);
  Add('A', DL, 'Alpha', F1);
  Add('A', DL, 'Alfa', F2);
  VRow := RowOf(Rows, 'A', DL);
  Assert.AreEqual('tie', RcStatusName(VRow.Status), 'one source twice is one vote: 1-1');
end;

procedure TDLV169TtReconRuleTest.N1_Normalisation;
begin
  Assert.AreEqual(RcNormalise('FIELD_PROPS:MaxValue', '100.000000000000000000'), RcNormalise('FIELD_PROPS:MaxValue', '100'));
  Assert.AreEqual(RcNormalise('FIELD_PROPS:ReadOnly', 'True'), RcNormalise('FIELD_PROPS:ReadOnly', 'true'));
  Assert.AreEqual(RcNormalise('VISIBLE', '1'), RcNormalise('VISIBLE', 'True'));
  Assert.AreEqual(RcNormalise('FIELD_PROPS:DisplayValues', '''Yes;No'''), RcNormalise('FIELD_PROPS:DisplayValues', '''Yes;No'''));
  Assert.AreNotEqual(RcNormalise('DISPLAY_FORMAT', '0.00'), RcNormalise('DISPLAY_FORMAT', '0.0'), False, 'a format is text');
  Assert.AreEqual(RcNormalise('DISPLAY_FORMAT', '''0.00'''), RcNormalise('DISPLAY_FORMAT', '0.00'), 'a quoted grid format');
  Assert.AreNotEqual(RcNormalise(DL, 'Qty'), RcNormalise(DL, 'QTY'), False, 'captions keep their case');
end;

procedure TDLV169TtReconRuleTest.M1_MergeFieldProp;
begin
  Assert.AreEqual('Precision = 2'#13#10'ReadOnly = True', RcMergeFieldProp('ReadOnly = True', 'Precision', '2', False));
  Assert.AreEqual('Precision = 4'#13#10'ReadOnly = True',
    RcMergeFieldProp('Precision = 2'#13#10'ReadOnly = True', 'precision', '4', False));
  Assert.AreEqual('ReadOnly = True', RcMergeFieldProp('Precision = 2'#13#10'ReadOnly = True', 'Precision', '', True));
  Assert.AreEqual('', RcMergeFieldProp('Precision = 2', 'Precision', '', True));
  Assert.AreEqual('2', RcFieldPropValue('Precision = 2'#13#10'ReadOnly = True', 'PRECISION'));
end;

procedure TDLV169TtReconRuleTest.G1_GridFacts;
var
  VFacts: TArray<TArray<string>>;
begin
  VFacts := RcGridFacts('Properties.Alignment.Horz = taRightJustify'#13#10'Properties.DisplayFormat = ''0.00'''#13#10 +
    'Properties.EditMask = ''!99'''#13#10'Properties.ReadOnly = True');
  Assert.AreEqual<Integer>(3, Length(VFacts));  // dl:ok magic-literal@baa5 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
  Assert.AreEqual('ALIGNMENT', VFacts[0][0]);
  Assert.AreEqual('1', VFacts[0][1]);
  Assert.AreEqual('DISPLAY_FORMAT', VFacts[1][0]);
  Assert.AreEqual('0.00', VFacts[1][1]);
  Assert.AreEqual(RC_FIELD_PROPS_PREFIX + 'EditMask', VFacts[2][0]);
end;

procedure TDLV169TtReconRuleTest.K1_PicksFile;
var
  VPicks: TArray<TRcPick>;
  VPlan: string;
begin
  VPicks := RcParsePicks(['# plan abc', '# a comment', 'T|A|DISPLAY_LABEL'#9'2', 'T|B|DISPLAY_LABEL'#9'=Two\nLines',
    'T|C|DISPLAY_LABEL'#9'keep', 'T|D|DISPLAY_LABEL'#9'preselect', ''], VPlan);
  Assert.AreEqual('abc', VPlan);
  Assert.AreEqual<Integer>(4, Length(VPicks));  // dl:ok magic-literal@8064 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
  Assert.IsTrue(VPicks[0].Kind = rpkAlternative);
  Assert.AreEqual<Integer>(2, VPicks[0].Id);
  Assert.IsTrue(VPicks[1].Kind = rpkTyped);
  Assert.AreEqual('Two'#13#10'Lines', VPicks[1].Value);
  Assert.IsTrue(VPicks[2].Kind = rpkKeep);
  Assert.IsTrue(VPicks[3].Kind = rpkPreselect);
  Assert.WillRaise(procedure begin RcParsePicks(['T|A|X'#9'1'], VPlan); end, ERcPickError, 'no plan line');
  Assert.WillRaise(procedure begin RcParsePicks(['# plan a', 'T|A|X 1'], VPlan); end, ERcPickError, 'no TAB');
  Assert.WillRaise(procedure begin RcParsePicks(['# plan a', 'T|A|X'#9'1', 't|a|x'#9'2'], VPlan); end, ERcPickError,
    'a key twice');
  Assert.WillRaise(procedure begin RcParsePicks(['# plan a', 'T|A|X'#9'maybe'], VPlan); end, ERcPickError, 'unknown');
end;

procedure TDLV169TtReconRuleTest.D1_LineDiff;
begin
  Assert.AreEqual('', RcLineDiff('a'#10'b', 'a'#10'b'));
  Assert.AreEqual('  a'#10'- b'#10'+ c', RcLineDiff('a'#10'b', 'a'#10'c'));
end;

procedure TDLV169TtReconRuleTest.H1_PlanHash;
var
  VBefore: string;
  VFilter: TRcFilter;
begin
  Add('A', DL, 'Alpha', F1);
  Add('A', DL, 'Alfa', F2);
  VBefore := RcPlanHash(Rows);
  Assert.AreEqual<Integer>(40, Length(VBefore));  // dl:ok large-magic-number@31d2, magic-literal@31d2 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
  VFilter := Default(TRcFilter);
  VFilter.Tables := ['NOPE'];
  Assert.IsFalse(RcListed(Rows[0], VFilter), 'the filter hides the row');
  Assert.AreEqual(VBefore, RcPlanHash(Rows), 'the hash is the rows'', not the listing''s');
  Add('A', DL, 'Alpha', F3);
  Assert.AreNotEqual(VBefore, RcPlanHash(Rows), False, 'one more vote is another plan');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169TtReconRuleTest);

end.
