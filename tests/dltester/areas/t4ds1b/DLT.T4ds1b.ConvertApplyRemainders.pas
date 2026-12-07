unit DLT.T4ds1b.ConvertApplyRemainders;

/// <summary>Twin of run_convert_apply.ps1, part 3 of 3 (PHASE 6 to 9): the typed REMAINDER items of apply/1 -- an #apply that matches nothing is `mapping-not-applied` (rule_line = the #apply line), a #default that a #link already carries does not fire and is `default-rule-superseded` (the source value survives into the T block), a source absent because it sits at its declared default is carried explicitly and reported in `resolved_defaults` (not in items[]) while a source with no default clause is only named by the narrowed `defaults-may-diverge` note, and the remainders found inside an OWNED PART reach apply/1 exactly once.</summary>
/// <remarks>1:1 with the runner's Check lines of phases 6 to 9. Every phase pairs a negative assertion with a positive control, as the runner does. Part 1 is DLT.T4ds1b.ConvertApplyDry, part 2 DLT.T4ds1b.ConvertApplyWrite. Category t4ds1b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_apply.ps1 twin, part 3 (mapping, default, resolved defaults, owned part).</summary>
  [TestFixture]
  [Category('t4ds1b')]
  TDLT4ds1bConvertApplyRemaindersTest = class
  strict private
    FRec: TC4Rec;
    procedure Chk(const pId: string; pOk: Boolean; const pDetail: string = '');
  public
    /// <summary>Runs phases 6 to 9 once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ConvertApplyRemaindersCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Math,
  System.RegularExpressions,
  DLT.T4ds1b.ConvertApplyKit;  // dl:unit DLT.T4ds1b.ConvertApplyKit accepted

procedure TDLT4ds1bConvertApplyRemaindersTest.Chk(const pId: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(pId, pOk, pDetail);
end;

function Head(const pRaw: string; pLen: Integer): string;
begin
  Result:= pRaw.Substring(0, Min(pLen, pRaw.Length));
end;

function DfmPlanOf(const pRaw: string): string;
begin
  var M: TMatch:= TRegEx.Match(pRaw, '(?m)^File: MyForm\.dfm\r?\n([\s\S]*?)^File: ');
  Result:= (if M.Success then M.Groups[1].Value else '');
end;

procedure TDLT4ds1bConvertApplyRemaindersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds1bcarem');
  var E: TCAEnv:= TCAEnv.Create(Fx);
  try
    var Phase6: string:= Fx.P('phase6-mapping');
    var Phase7: string:= Fx.P('phase7-default');
    var Phase8: string:= Fx.P('phase8-resolved');
    var Phase9: string:= Fx.P('phase9-ownedpart');
    E.NewFixture('phase6-mapping');
    E.NewFixture('phase7-default');
    E.NewFixture('phase8-resolved');
    E.NewPartFixture('phase9-ownedpart');
    var MapRulesPath: string:= E.Book('rules-mapping.txt', 'rules-mapping');
    var DefRulesPath: string:= E.Book('rules-default.txt', 'rules-default');
    var ResolvedRulesPath: string:= E.Book('rules-resolved.txt', 'rules-resolved');
    var PartRulesPath: string:= E.Book('rules-part.txt', 'rules-part');
    E.IndexAll;

    // ===== PHASE 6: an #apply that matches nothing is REMAINDER, typed and reported =====
    var Map: TCARun:= E.Apply(Phase6, 'MyForm.pas', MapRulesPath, [], True);
    var MapJson: TCARun:= E.Apply(Phase6, 'MyForm.pas', MapRulesPath, ['--format', 'json'], False);
    Chk('mapping: dry-run exits 0', Map.Code = 0, Format('exit=%d', [Map.Code]));
    var MapWarn: string:= Block(Map.Raw, 'Warnings');
    Chk('mapping: Warnings block names the mapping (CapMap)', Mt(MapWarn, 'CapMap'), 'block=' + MapWarn);
    var MapDoc: TJSONObject:= E.Doc(MapJson.Raw);
    Chk('mapping: json parses', MapDoc <> nil, 'raw=' + Head(MapJson.Raw, RAW_SNIP_SHORT));
    if MapDoc <> nil then
    begin
      var Mna: TArray<TJSONValue>:= ItemsOfKind(MapDoc, 'mapping-not-applied');
      Chk('mapping: a mapping-not-applied item is emitted', Length(Mna) >= 1, Format('count=%d', [Length(Mna)]));
      if Length(Mna) >= 1 then
      begin
        Chk('mapping: item is reported in the warnings field', JStr(Mna[0], 'field') = 'warnings', 'field=' + JStr(Mna[0], 'field'));
        Chk('mapping: item rule_line is the #apply line (4)', JInt(Mna[0], 'rule_line') = 4, 'rule_line=' + JStr(Mna[0], 'rule_line'));  // dl:ok magic-literal@65f5 -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
        Chk('mapping: item names the source path (Caption)', JStr(Mna[0], 'path') = 'Caption', 'path=' + JStr(Mna[0], 'path'));
      end;
      Chk('mapping: resolved_defaults is present (always, [] when empty)', JHas(MapDoc, 'resolved_defaults'), 'key omitted');
      Chk('mapping: items.Count still equals the sum of the six arrays', JCnt(MapDoc, 'items') = SixSum(MapDoc), Format('items=%d sum=%d', [JCnt(MapDoc, 'items'), SixSum(MapDoc)]));
    end;

    // ===== PHASE 7: a #default on a path a #link already carries does NOT fire =====
    var Def: TCARun:= E.Apply(Phase7, 'MyForm.pas', DefRulesPath, [], True);  // dl:ok duplicate-code@f5b2 -- REVIEWED 2026-12-06 DTEST4D: the runner repeats the same check shape once per phase; each Chk keeps the runner line it transcribes
    var DefJson: TCARun:= E.Apply(Phase7, 'MyForm.pas', DefRulesPath, ['--format', 'json'], False);
    Chk('default: dry-run exits 0', Def.Code = 0, Format('exit=%d', [Def.Code]));
    var DefWarn: string:= Block(Def.Raw, 'Warnings');
    Chk('default: Warnings block reports the ignored #default', Mt(DefWarn, 'did not fire'), 'block=' + DefWarn);
    var DefDoc: TJSONObject:= E.Doc(DefJson.Raw);
    Chk('default: json parses', DefDoc <> nil, 'raw=' + Head(DefJson.Raw, RAW_SNIP_SHORT));
    if DefDoc <> nil then
    begin
      var Dsu: TArray<TJSONValue>:= ItemsOfKind(DefDoc, 'default-rule-superseded');
      Chk('default: a default-rule-superseded item is emitted', Length(Dsu) >= 1, Format('count=%d', [Length(Dsu)]));
      Chk('default: the pre-rename spelling default-superseded is NOT emitted', Length(ItemsOfKind(DefDoc, 'default-superseded')) = 0, 'the retired spelling is still on the wire');
      if Length(Dsu) >= 1 then
      begin
        Chk('default: item is reported in the warnings field', JStr(Dsu[0], 'field') = 'warnings', 'field=' + JStr(Dsu[0], 'field'));
        Chk('default: item rule_line is the #default line (3)', JInt(Dsu[0], 'rule_line') = 3, 'rule_line=' + JStr(Dsu[0], 'rule_line'));  // dl:ok magic-literal@1db7 -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
        Chk('default: item names the target path (Text)', JStr(Dsu[0], 'path') = 'Text', 'path=' + JStr(Dsu[0], 'path'));
        Chk('default: item text names BOTH the ignored value and the winner', Mt(JStr(Dsu[0], 'text'), 'Zzz') and Mt(JStr(Dsu[0], 'text'), 'Hi'), 'text=' + JStr(Dsu[0], 'text'));
      end;
      var DfmTxt: string:= DfmPlanOf(Def.Raw);
      Chk('default: the .dfm edit plan was located', DfmTxt <> '', 'raw=' + Def.Raw);
      Chk('default: the SOURCE value reaches the T block', Mt(DfmTxt, 'Text = ''Hi'''), 'dfm=' + DfmTxt);
      Chk('default: the #default value is NOT written into the T block', not Mt(DfmTxt, 'Zzz'), 'dfm=' + DfmTxt);
      Chk('default: resolved_defaults is present (always, [] when empty)', JHas(DefDoc, 'resolved_defaults'), 'key omitted');
      Chk('default: items.Count still equals the sum of the six arrays', JCnt(DefDoc, 'items') = SixSum(DefDoc), Format('items=%d sum=%d', [JCnt(DefDoc, 'items'), SixSum(DefDoc)]));
    end;

    // ===== PHASE 8: a source absent BECAUSE it sits at its declared default is carried and reported =====
    var Res: TCARun:= E.Apply(Phase8, 'MyForm.pas', ResolvedRulesPath, [], True);
    var ResJson: TCARun:= E.Apply(Phase8, 'MyForm.pas', ResolvedRulesPath, ['--format', 'json'], False);
    Chk('resolved: dry-run exits 0', Res.Code = 0, Format('exit=%d', [Res.Code]));
    var ResDoc: TJSONObject:= E.Doc(ResJson.Raw);
    Chk('resolved: json parses', ResDoc <> nil, 'raw=' + Head(ResJson.Raw, RAW_SNIP_SHORT));
    if ResDoc <> nil then
    begin
      var Dr: TArray<TJSONValue>:= ItemsOfKind(ResDoc, 'default-resolved');
      Chk('resolved: default-resolved is GONE from items[]', Length(Dr) = 0, Format('count=%d -- items[] is the array the converter dispatches on', [Length(Dr)]));
      var NotesHit: Integer:= 0;
      if JArr(ResDoc, 'reemit_notes') <> nil then
        for var N: TJSONValue in JArr(ResDoc, 'reemit_notes') do
          if Mt(N.Value, 'absent from the DFM') then
            Inc(NotesHit);
      Chk('resolved: reemit_notes no longer carries the resolved prose', NotesHit = 0, Format('count=%d', [NotesHit]));
      Chk('resolved: resolved_defaults key is present', JHas(ResDoc, 'resolved_defaults'), 'the key must always be present, [] when empty -- same contract as the six arrays');
      var Rd: TArray<TJSONValue>:= nil;
      if JArr(ResDoc, 'resolved_defaults') <> nil then
        for var Q: TJSONValue in JArr(ResDoc, 'resolved_defaults') do
          if Q is not TJSONNull then
            Rd:= Rd + [Q];
      Chk('resolved: resolved_defaults has exactly ONE entry', Length(Rd) = 1, Format('count=%d -- POSITIVE: the work is still reported, just elsewhere', [Length(Rd)]));
      if Length(Rd) >= 1 then
      begin
        Chk('resolved: entry names the instance (Edit1)', JStr(Rd[0], 'instance') = 'Edit1', 'instance=' + JStr(Rd[0], 'instance'));
        Chk('resolved: entry names the SOURCE path (Enabled)', JStr(Rd[0], 'from_path') = 'Enabled', 'from_path=' + JStr(Rd[0], 'from_path'));
        Chk('resolved: entry names the TARGET path (Enabled2)', JStr(Rd[0], 'to_path') = 'Enabled2', 'to_path=' + JStr(Rd[0], 'to_path'));
        Chk('resolved: entry carries the resolved VALUE (True)', SameText(JStr(Rd[0], 'value'), 'True'), 'value=' + JStr(Rd[0], 'value'));
        Chk('resolved: entry rule_line is the #link that carried it (3)', JInt(Rd[0], 'rule_line') = 3, 'rule_line=' + JStr(Rd[0], 'rule_line'));  // dl:ok magic-literal@8d3b -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
        Chk('resolved: entry line anchors the instance block (>0)', JInt(Rd[0], 'line') > 0, 'line=' + JStr(Rd[0], 'line'));
      end;
      var DfmB: string:= DfmPlanOf(Res.Raw);
      Chk('resolved: the .dfm edit plan was located', DfmB <> '', 'raw=' + Res.Raw);
      Chk('resolved: F''s resolved default is written explicitly (Enabled2 = True)', Mt(DfmB, 'Enabled2\s*=\s*True'), 'dfm=' + DfmB);
      Chk('resolved: CONTROL -- a source with no default clause is NOT carried', not Mt(DfmB, 'Hint2'), 'dfm=' + DfmB);
      var Dv: TArray<TJSONValue>:= ItemsOfKind(ResDoc, 'defaults-may-diverge');
      Chk('resolved: CONTROL -- the narrowed divergence note fires and NAMES it', (Length(Dv) >= 1) and Mt(JStr(Dv[0], 'text'), 'Hint'),
        Format('count=%d text=%s', [Length(Dv), (if Length(Dv) >= 1 then JStr(Dv[0], 'text') else '')]));
      Chk('resolved: items.Count still equals the sum of the six arrays', JCnt(ResDoc, 'items') = SixSum(ResDoc), Format('items=%d sum=%d', [JCnt(ResDoc, 'items'), SixSum(ResDoc)]));
      var Rem: Integer:= 0;
      if JArr(ResDoc, 'items') <> nil then
        for var It: TJSONValue in JArr(ResDoc, 'items') do
          if (JStr(It, 'field') = 'todos') or (JStr(It, 'field') = 'reemit_notes') or (JStr(It, 'field') = 'warnings') then
            Inc(Rem);
      Chk('resolved: POSITIVE CONTROL items[] still carries the remainder', Rem >= 1, Format('count=%d -- if this is 0 the array is empty for the WRONG reason', [Rem]));
    end;
    // TEXT MODE must not re-create the flood it was moved out of.
    Chk('resolved: text mode carries a ResolvedDefaults summary', Mt(Res.Raw, '(?m)^ResolvedDefaults:'), 'text mode must account for the carried values without listing them all');
    Chk('resolved: the text summary states the COUNT and points at --format json', Mt(Res.Raw, '1 property value') and Mt(Res.Raw, '--format json'), 'a bare heading would say the work happened without saying how much');
    var RnB: string:= Block(Res.Raw, '(?m)^ReemitNotes');
    Chk('resolved: the ReemitNotes text block no longer lists the resolved lines', not Mt(RnB, 'absent from the DFM'), 'block=' + RnB);

    // ===== PHASE 9: remainders found inside an OWNED PART reach apply/1 -- exactly once =====
    var Part: TCARun:= E.Apply(Phase9, 'PartForm.pas', PartRulesPath, [], True);  // dl:ok duplicate-code@e981 -- REVIEWED 2026-12-06 DTEST4D: the runner repeats the same check shape once per phase; each Chk keeps the runner line it transcribes
    var PartJson: TCARun:= E.Apply(Phase9, 'PartForm.pas', PartRulesPath, ['--format', 'json'], False);
    Chk('part: dry-run exits 0', Part.Code = 0, Format('exit=%d', [Part.Code]));
    var PartDoc: TJSONObject:= E.Doc(PartJson.Raw);
    Chk('part: json parses', PartDoc <> nil, 'raw=' + Head(PartJson.Raw, RAW_SNIP));
    if PartDoc <> nil then
    begin
      var Pdsu: TArray<TJSONValue>:= ItemsOfKind(PartDoc, 'default-rule-superseded');
      Chk('part: the part''s superseded #default reaches apply/1', Length(Pdsu) >= 1, Format('count=%d', [Length(Pdsu)]));
      Chk('part: it is reported EXACTLY ONCE (re-applying the HandleNested fold makes this 2)', Length(Pdsu) = 1,
        Format('count=%d -- a second copy means the same remainder is being reported twice under two path conventions', [Length(Pdsu)]));
      if Length(Pdsu) >= 1 then
        Chk('part: its path is the part-local leaf (Width), the part being its own instance', JStr(Pdsu[0], 'path') = 'Width', 'path=' + JStr(Pdsu[0], 'path'));
      var Pna: TArray<TJSONValue>:= ItemsOfKind(PartDoc, 'mapping-not-applied');
      Chk('part: the part''s unmatched #apply reaches apply/1', Length(Pna) >= 1, Format('count=%d', [Length(Pna)]));
      Chk('part: it too is reported EXACTLY ONCE', Length(Pna) = 1, Format('count=%d', [Length(Pna)]));
      var Prd: TArray<TJSONValue>:= nil;
      if JArr(PartDoc, 'resolved_defaults') <> nil then
        for var Q: TJSONValue in JArr(PartDoc, 'resolved_defaults') do
          if (Q is not TJSONNull) and (JStr(Q, 'instance') = 'Col1') then
            Prd:= Prd + [Q];
      Chk('part: the part''s resolved default reaches resolved_defaults, exactly once', Length(Prd) = 1,
        Format('count=%d -- 0 = parts do not resolve; 2 = both paths resolved and it is double-reported', [Length(Prd)]));
      if Length(Prd) >= 1 then
        Chk('part: it names the part-local source leaf (Flag)', JStr(Prd[0], 'from_path') = 'Flag', 'from_path=' + JStr(Prd[0], 'from_path'));
      Chk('part: POSITIVE CONTROL Flag2 = True is written into Col1''s block', Mt(Part.Raw, 'Flag2\s*=\s*True'), 'the part-level #link did not carry the resolved default into the plan');
      Chk('part CONTROL: Col1 is NOT declared in the .pas, so it is genuinely a nested part', Mt(Part.Raw, 'could not locate field declaration "Col1: TOldCol"'), 'the fixture must not quietly acquire a Col1 field declaration');
      Chk('part: resolved_defaults is present (always, [] when empty)', JHas(PartDoc, 'resolved_defaults'), 'key omitted');
      Chk('part: items.Count still equals the sum of the six arrays', JCnt(PartDoc, 'items') = SixSum(PartDoc), Format('items=%d sum=%d', [JCnt(PartDoc, 'items'), SixSum(PartDoc)]));
    end;
  finally
    E.Free;
    Fx.Free;
  end;
end;

procedure TDLT4ds1bConvertApplyRemaindersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds1bConvertApplyRemaindersTest.T1ConvertApplyRemaindersCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  // IDS-BEGIN (generated from the Chk calls of this unit; 57 ids)
  TC4Registry.Add('T1ConvertApplyRemaindersCheck', [
    'mapping: dry-run exits 0',
    'mapping: Warnings block names the mapping (CapMap)',
    'mapping: json parses',
    'mapping: a mapping-not-applied item is emitted',
    'mapping: item is reported in the warnings field',
    'mapping: item rule_line is the #apply line (4)',
    'mapping: item names the source path (Caption)',
    'mapping: resolved_defaults is present (always, [] when empty)',
    'mapping: items.Count still equals the sum of the six arrays',
    'default: dry-run exits 0',
    'default: Warnings block reports the ignored #default',
    'default: json parses',
    'default: a default-rule-superseded item is emitted',
    'default: the pre-rename spelling default-superseded is NOT emitted',
    'default: item is reported in the warnings field',
    'default: item rule_line is the #default line (3)',
    'default: item names the target path (Text)',
    'default: item text names BOTH the ignored value and the winner',
    'default: the .dfm edit plan was located',
    'default: the SOURCE value reaches the T block',
    'default: the #default value is NOT written into the T block',
    'default: resolved_defaults is present (always, [] when empty)',
    'default: items.Count still equals the sum of the six arrays',
    'resolved: dry-run exits 0',
    'resolved: json parses',
    'resolved: default-resolved is GONE from items[]',
    'resolved: reemit_notes no longer carries the resolved prose',
    'resolved: resolved_defaults key is present',
    'resolved: resolved_defaults has exactly ONE entry',
    'resolved: entry names the instance (Edit1)',
    'resolved: entry names the SOURCE path (Enabled)',
    'resolved: entry names the TARGET path (Enabled2)',
    'resolved: entry carries the resolved VALUE (True)',
    'resolved: entry rule_line is the #link that carried it (3)',
    'resolved: entry line anchors the instance block (>0)',
    'resolved: the .dfm edit plan was located',
    'resolved: F''s resolved default is written explicitly (Enabled2 = True)',
    'resolved: CONTROL -- a source with no default clause is NOT carried',
    'resolved: CONTROL -- the narrowed divergence note fires and NAMES it',
    'resolved: items.Count still equals the sum of the six arrays',
    'resolved: POSITIVE CONTROL items[] still carries the remainder',
    'resolved: text mode carries a ResolvedDefaults summary',
    'resolved: the text summary states the COUNT and points at --format json',
    'resolved: the ReemitNotes text block no longer lists the resolved lines',
    'part: dry-run exits 0',
    'part: json parses',
    'part: the part''s superseded #default reaches apply/1',
    'part: it is reported EXACTLY ONCE (re-applying the HandleNested fold makes this 2)',
    'part: its path is the part-local leaf (Width), the part being its own instance',
    'part: the part''s unmatched #apply reaches apply/1',
    'part: it too is reported EXACTLY ONCE',
    'part: the part''s resolved default reaches resolved_defaults, exactly once',
    'part: it names the part-local source leaf (Flag)',
    'part: POSITIVE CONTROL Flag2 = True is written into Col1''s block',
    'part CONTROL: Col1 is NOT declared in the .pas, so it is genuinely a nested part',
    'part: resolved_defaults is present (always, [] when empty)',
    'part: items.Count still equals the sum of the six arrays'
  ]);
  // IDS-END
  TDUnitX.RegisterTestFixture(TDLT4ds1bConvertApplyRemaindersTest);

end.
