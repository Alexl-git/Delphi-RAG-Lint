unit DLT.T4ds1b.ConvertApplyDry;

/// <summary>Twin of run_convert_apply.ps1, part 1 of 3 (PHASE 1, 4 and 5): the DRY-RUN of `convert-apply --unit MyForm.pas --rules rules.txt --db D` shows the five surfaces (declaration retype, uses-add, .dfm re-emit with the moved-depth Style.Active.Font.Size and the OnClick2 event, access-site rewrite, runtime-creator retype with its TODO), writes nothing; a #link with a ': Cast' is skipped on the .pas side and warns; `--format json` emits schema apply/1 with the six arrays mirrored exactly by items[].</summary>
/// <remarks>1:1 with the runner's Check lines of those phases (index exits 0 and phase 1: 57, phase 4: 8, phase 5: 33 when the document parses). Parts 2 and 3 are DLT.T4ds1b.ConvertApplyWrite (phases 2 and 3) and DLT.T4ds1b.ConvertApplyRemainders (phases 6 to 9); together 177 tests, the runner's 177. Every engine call is a spawned engine (TT3.Go); the fixture folders and rule books are the runner's, extracted into areas\t4ds1b\fixtures\convapply. Category t4ds1b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_apply.ps1 twin, part 1 (dry-run, cast skip, json).</summary>
  [TestFixture]
  [Category('t4ds1b')]
  TDLT4ds1bConvertApplyDryTest = class
  strict private
    FRec: TC4Rec;
    procedure Chk(const pId: string; pOk: Boolean; const pDetail: string = '');
  public
    /// <summary>Runs phases 1, 4 and 5 once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ConvertApplyDryCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.StrUtils,
  System.RegularExpressions,
  DLT.T4ds1b.ConvertApplyKit;  // dl:unit DLT.T4ds1b.ConvertApplyKit accepted

procedure TDLT4ds1bConvertApplyDryTest.Chk(const pId: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(pId, pOk, pDetail);
end;

procedure TDLT4ds1bConvertApplyDryTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds1bcadry');
  var E: TCAEnv:= TCAEnv.Create(Fx);
  try
    var Phase1: string:= Fx.P('phase1-dryrun');
    var Phase4: string:= Fx.P('phase4-castskip');
    E.NewFixture('phase1-dryrun');
    E.NewFixture('phase4-castskip');
    var RulesPath: string:= E.Book('rules.txt', 'rules-main');
    var CastRulesPath: string:= E.Book('rules-cast.txt', 'rules-cast');
    var CastBefore: TBytes:= TFile.ReadAllBytes(TPath.Combine(Phase4, 'MyForm.pas'));
    var Ix: TCARun:= E.IndexAll;
    Chk('index exits 0', Ix.Code = 0, Format('exit=%d; %s', [Ix.Code, Ix.Raw]));

    // ===== PHASE 1: convert-apply --unit MyForm.pas --rules rules.txt --db db  (DRY-RUN, no --apply) =====
    var MyForm: string:= TPath.Combine(Phase1, 'MyForm.pas');
    var MyFormDfm: string:= TPath.Combine(Phase1, 'MyForm.dfm');
    var BeforeBytes: TBytes:= TFile.ReadAllBytes(MyForm);
    var BeforeDfmBytes: TBytes:= TFile.ReadAllBytes(MyFormDfm);
    var Ap: TCARun:= E.Apply(Phase1, 'MyForm.pas', RulesPath, [], True);
    var R: string:= Ap.Raw;
    Chk('convert-apply exits 0', Ap.Code = 0, Format('exit=%d', [Ap.Code]));
    Chk('shows FromType token TOldEdit', Mt(R, 'TOldEdit'), 'raw=' + R);
    Chk('shows ToType replacement TNewEdit', Mt(R, 'TNewEdit'), 'raw=' + R);
    Chk('shows MyForm.pas as the edited file', Mt(R, TRegEx.Escape('MyForm.pas')), 'raw=' + R);
    Chk('shows uses-add of NewEditUnit', Mt(R, 'NewEditUnit'), 'raw=' + R);
    Chk('shows MyForm.dfm as an edited file', Mt(R, TRegEx.Escape('MyForm.dfm')), 'raw=' + R);
    Chk('shows .dfm delete-lines preview for the old 7-line block', Mt(R, 'delete lines 2\.\.8'), 'raw=' + R);
    Chk('shows re-emitted .dfm header TNewEdit', Mt(R, 'object Edit1: TNewEdit'), 'raw=' + R);
    Chk('shows re-emitted Text = ''Hi''', Mt(R, 'Text\s*=\s*''Hi'''), 'raw=' + R);
    Chk('shows moved-depth path Style.Active.Font.Size (DOTTED, loadable)', Mt(R, 'Style\.Active\.Font\.Size\s*=\s*12'), 'raw=' + R);
    Chk('shows NO classless object header (EClassNotFound at form load)', not Mt(R, '(?m)^[ \t]*object[ \t]+[A-Za-z_]\w*[ \t]*\r?$'), 'raw=' + R);
    Chk('DISCRIMINATION the real component header is still CLASSED', Mt(R, 'object Edit1: TNewEdit'), 'raw=' + R);
    Chk('shows moved-depth Size = 12 preserved', Mt(R, 'Size\s*=\s*12'), 'raw=' + R);
    Chk('shows re-emitted event OnClick2 = MyForm1Click', Mt(R, 'OnClick2\s*=\s*MyForm1Click'), 'raw=' + R);
    Chk('shows creator retype -> TNewEdit.Create', Mt(R, 'TNewEdit'), 'raw=' + R);
    Chk('shows TODO marker for verify creator TNewEdit', Mt(R, TRegEx.Escape('TODO') + '.*verify creator for TNewEdit'), 'raw=' + R);
    Chk('shows TODO marker names TOldEdit.Create as the original', Mt(R, TRegEx.Escape('TOldEdit.Create')), 'raw=' + R);
    Chk('dry-run output has an AccessSites: block', Mt(R, 'AccessSites:'), 'raw=' + R);
    var AccessBlock: string:= Block(R, 'AccessSites');
    Chk('AccessSites block lists Edit1 Caption -> Text', Mt(AccessBlock, 'Edit1.*Caption.*Text'), 'block=' + AccessBlock);
    var Edit1AccessCount: Integer:= CountRx(AccessBlock, 'Edit1');
    Chk('AccessSites block lists BOTH Edit1.Caption sites (write + read)', Edit1AccessCount >= 2, Format('count=%d; block=%s', [Edit1AccessCount, AccessBlock]));
    Chk('AccessSites block does NOT mention Other (not a converted instance)', not Mt(AccessBlock, 'Other'), 'block=' + AccessBlock);
    var TextReplaceCount: Integer:= CountRx(R, '->\s*"Text"');
    Chk('at least 2 replace-to-Text edits in the plan (Edit1.Caption write+read)', TextReplaceCount >= 2, Format('count=%d; raw=%s', [TextReplaceCount, R]));
    Chk('dry-run output has a Todos: block', Mt(R, 'Todos:'), 'raw=' + R);
    Chk('Todos block lists the verify-creator marker', Mt(R, 'Todos:[\s\S]*verify creator for TNewEdit'), 'raw=' + R);
    Chk('dry-run output has a CreatorSites: block', Mt(R, 'CreatorSites:'), 'raw=' + R);
    var CreatorBlock: string:= Block(R, 'CreatorSites');
    Chk('CreatorSites block names the retyped ctor TOldEdit.Create -> TNewEdit.Create', Mt(CreatorBlock, 'TOldEdit\.Create\s*->\s*TNewEdit\.Create'), 'block=' + CreatorBlock);
    Chk('dry-run output has a ReemitNotes: block', Mt(R, 'ReemitNotes:'), 'raw=' + R);
    var ReemitBlock: string:= Block(R, 'ReemitNotes');
    Chk('ReemitNotes block reports the synthesized intermediates', Mt(ReemitBlock, 'created Style'), 'block=' + ReemitBlock);
    Chk('the blanket divergence note is silent when every source resolved', not Mt(ReemitBlock, 'defaults may diverge'), 'block=' + ReemitBlock);
    Chk('report blocks are blank-line separated', Mt(R, '\r?\n\r?\nCreatorSites:'), 'raw=' + R);
    Chk('no false creator TODO for ClassName', not Mt(R, TRegEx.Escape('verify creator for TNewEdit (was TOldEdit.ClassName)')), 'raw=' + R);
    var TodosBlock: string:= Block(R, 'Todos');
    var TodoMarkerCount: Integer:= CountRx(TodosBlock, TRegEx.Escape('TODO: drag-lint convert -- verify creator'));
    Chk('exactly 1 verify-creator TODO marker in Todos: block (Create only, not ClassName)', TodoMarkerCount = 1, Format('count=%d; block=%s', [TodoMarkerCount, TodosBlock]));
    Chk('report mentions Edit1 instance', Mt(R, 'Edit1'), 'raw=' + R);
    Chk('MyForm.pas byte-unchanged after dry-run', SameAsFile(BeforeBytes, MyForm), Format('before=%dB', [Length(BeforeBytes)]));
    Chk('MyForm.dfm byte-unchanged after dry-run', SameAsFile(BeforeDfmBytes, MyFormDfm), Format('before=%dB', [Length(BeforeDfmBytes)]));
    Chk('no .bak written', not TFile.Exists(MyForm + '.bak'));
    Chk('no .dfm.bak written', not TFile.Exists(MyFormDfm + '.bak'));
    Chk('no .BCK1 written (dry-run)', not TFile.Exists(MyForm + '.BCK1'));
    Chk('no recovery.txt written (dry-run)', not TFile.Exists(TPath.Combine(Phase1, 'recovery.txt')));

    // ===== PHASE 4: a #link carrying a ': Cast' is SKIPPED on the .pas side, and warns =====
    var Cast: TCARun:= E.Apply(Phase4, 'MyForm.pas', CastRulesPath, [], True);
    var CR: string:= Cast.Raw;
    Chk('cast: dry-run exits 0', Cast.Code = 0, Format('exit=%d', [Cast.Code]));
    Chk('cast: warns that the link was SKIPPED on the .pas side', Mt(CR, 'SKIPPED on the \.pas side'), 'raw=' + CR);
    var WarnBlock: string:= Block(CR, 'Warnings');
    Chk('cast: warning names the cast (Round)', Mt(WarnBlock, 'Round'), 'block=' + WarnBlock);
    Chk('cast: warning names the rule (Text <- Caption)', Mt(WarnBlock, 'Text\s*<-\s*Caption'), 'block=' + WarnBlock);
    Chk('cast: warning names the rule line number', Mt(WarnBlock, 'line \d+'), 'block=' + WarnBlock);
    var CastTextReplaceCount: Integer:= CountRx(CR, '->\s*"Text"');
    Chk('cast: ZERO replace-to-Text edits (rename refused, not half-applied)', CastTextReplaceCount = 0, Format('count=%d; raw=%s', [CastTextReplaceCount, CR]));
    Chk('cast: the instance is still converted (Edit1 TOldEdit -> TNewEdit)', Mt(CR, 'Edit1:\s*TOldEdit\s*->\s*TNewEdit'), 'raw=' + CR);
    Chk('cast: MyForm.pas byte-unchanged after dry-run', SameAsFile(CastBefore, TPath.Combine(Phase4, 'MyForm.pas')), Format('before=%dB', [Length(CastBefore)]));

    // ===== PHASE 5: --format json emits schema apply/1 =====
    var Js: TCARun:= E.Apply(Phase1, 'MyForm.pas', RulesPath, ['--format', 'json'], False);
    Chk('json: exits 0', Js.Code = 0, Format('exit=%d', [Js.Code]));
    var D: TJSONObject:= E.Doc(Js.Raw);
    Chk('json: output parses as JSON (no stray text on stdout)', D <> nil, 'raw=' + Js.Raw.Substring(0, Min(RAW_SNIP, Js.Raw.Length)));
    if D <> nil then
    begin
      Chk('json: schema is apply/1', JStr(D, 'schema') = 'apply/1', 'schema=' + JStr(D, 'schema'));
      Chk('json: mode is dry-run', JStr(D, 'mode') = 'dry-run', 'mode=' + JStr(D, 'mode'));
      Chk('json: ok is true', SameText(JStr(D, 'ok'), 'true'), 'ok=' + JStr(D, 'ok'));
      var Fresh: TJSONValue:= D.GetValue('freshness');
      Chk('json: freshness.fresh is true', SameText(JStr(Fresh, 'fresh'), 'true'), 'fresh=' + JStr(Fresh, 'fresh'));
      Chk('json: edits_count is positive', JInt(D, 'edits_count') > 0, 'edits_count=' + JStr(D, 'edits_count'));
      var Missing: string:= '';
      for var K: string in ['converted', 'access_sites', 'creator_sites', 'todos', 'reemit_notes', 'warnings'] do
        if not JHas(D, K) then
          Missing:= Missing + (if Missing = '' then '' else ',') + K;
      Chk('json: all six report arrays present', Missing = '', 'missing=' + Missing);
      Chk('json: resolved_defaults is present too (always, [] when empty)', JHas(D, 'resolved_defaults'), 'absent key -- a consumer cannot tell "none" from "this engine does not report it"');
      Chk('json: items.Count equals the sum of the six arrays', JCnt(D, 'items') = SixSum(D), Format('items=%d sum=%d', [JCnt(D, 'items'), SixSum(D)]));
      var BadKind: Integer:= 0;
      var BadField: string:= '';
      var BadFieldN: Integer:= 0;
      if JArr(D, 'items') <> nil then
        for var It: TJSONValue in JArr(D, 'items') do
        begin
          if (Trim(JStr(It, 'kind')) = '') or (JStr(It, 'kind') = '?') then
            Inc(BadKind);
          var F: string:= JStr(It, 'field');
          if not MatchStr(F, ['converted', 'access_sites', 'creator_sites', 'todos', 'reemit_notes', 'warnings']) then
          begin
            Inc(BadFieldN);
            BadField:= BadField + (if BadField = '' then '' else ',') + F;
          end;
        end;
      Chk('json: every item has a real kind (no blank, no "?")', BadKind = 0, Format('bad=%d', [BadKind]));
      Chk('json: every item field names one of the six arrays', BadFieldN = 0, 'bad=' + BadField);
      var FormLines: TArray<string>:= TFile.ReadAllLines(MyForm, TEncoding.ASCII);
      var CtorLine: Integer:= 0;
      for var I: Integer:= 0 to High(FormLines) do
        if Mt(FormLines[I], 'TOldEdit\.Create') then
        begin
          CtorLine:= I + 1;
          Break;
        end;
      Chk('json: fixture has a TOldEdit.Create line to anchor against', CtorLine > 0, Format('line=%d', [CtorLine]));
      var Cv: TArray<TJSONValue>:= ItemsOfKind(D, 'creator-verify');
      Chk('json: exactly one creator-verify item', Length(Cv) = 1, Format('count=%d', [Length(Cv)]));
      if Length(Cv) = 1 then
      begin
        Chk('json: creator-verify item names instance Edit1', JStr(Cv[0], 'instance') = 'Edit1', 'instance=' + JStr(Cv[0], 'instance'));
        Chk('json: creator-verify item carries from_type TOldEdit', JStr(Cv[0], 'from_type') = 'TOldEdit', 'from_type=' + JStr(Cv[0], 'from_type'));
        Chk('json: creator-verify item carries to_type TNewEdit', JStr(Cv[0], 'to_type') = 'TNewEdit', 'to_type=' + JStr(Cv[0], 'to_type'));
        Chk('json: creator-verify item anchors at the TOldEdit.Create line', JInt(Cv[0], 'line') = CtorLine, Format('item=%d fixture=%d', [JInt(Cv[0], 'line'), CtorLine]));
        Chk('json: creator-verify item is reported in the todos field', JStr(Cv[0], 'field') = 'todos', 'field=' + JStr(Cv[0], 'field'));
      end;
      var Remainder: Integer:= 0;
      if JArr(D, 'items') <> nil then
        for var It: TJSONValue in JArr(D, 'items') do
          if (JStr(It, 'field') = 'todos') or (JStr(It, 'field') = 'reemit_notes') or (JStr(It, 'field') = 'warnings') then
            Inc(Remainder);
      Chk('json: remainder subset is non-empty for this fixture', Remainder > 0, Format('count=%d', [Remainder]));
    end;

    // The cast skip (Phase 4) must ALSO surface as a typed item, not only as prose.
    var CJs: TCARun:= E.Apply(Phase4, 'MyForm.pas', CastRulesPath, ['--format', 'json'], False);
    var CD: TJSONObject:= E.Doc(CJs.Raw);
    Chk('json: cast run parses as JSON', CD <> nil, 'raw=' + CJs.Raw.Substring(0, Min(RAW_SNIP, CJs.Raw.Length)));
    if CD <> nil then
    begin
      var Cna: TArray<TJSONValue>:= ItemsOfKind(CD, 'cast-not-applied');  // dl:ok duplicate-code@a2a2 -- REVIEWED 2026-12-06 DTEST4D: the runner repeats the same check shape once per phase; each Chk keeps the runner line it transcribes
      Chk('json: cast skip surfaces as a cast-not-applied item', Length(Cna) = 1, Format('count=%d', [Length(Cna)]));
      if Length(Cna) = 1 then
      begin
        Chk('json: cast-not-applied is reported in the warnings field', JStr(Cna[0], 'field') = 'warnings', 'field=' + JStr(Cna[0], 'field'));
        Chk('json: cast-not-applied carries the rules-file line number', JInt(Cna[0], 'rule_line') > 0, 'rule_line=' + JStr(Cna[0], 'rule_line'));
      end;
    end;
  finally
    E.Free;
    Fx.Free;
  end;
end;

procedure TDLT4ds1bConvertApplyDryTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds1bConvertApplyDryTest.T1ConvertApplyDryCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  // IDS-BEGIN (generated from the Chk calls of this unit; 72 ids)
  TC4Registry.Add('T1ConvertApplyDryCheck', [
    'index exits 0',
    'convert-apply exits 0',
    'shows FromType token TOldEdit',
    'shows ToType replacement TNewEdit',
    'shows MyForm.pas as the edited file',
    'shows uses-add of NewEditUnit',
    'shows MyForm.dfm as an edited file',
    'shows .dfm delete-lines preview for the old 7-line block',
    'shows re-emitted .dfm header TNewEdit',
    'shows re-emitted Text = ''Hi''',
    'shows moved-depth path Style.Active.Font.Size (DOTTED, loadable)',
    'shows NO classless object header (EClassNotFound at form load)',
    'DISCRIMINATION the real component header is still CLASSED',
    'shows moved-depth Size = 12 preserved',
    'shows re-emitted event OnClick2 = MyForm1Click',
    'shows creator retype -> TNewEdit.Create',
    'shows TODO marker for verify creator TNewEdit',
    'shows TODO marker names TOldEdit.Create as the original',
    'dry-run output has an AccessSites: block',
    'AccessSites block lists Edit1 Caption -> Text',
    'AccessSites block lists BOTH Edit1.Caption sites (write + read)',
    'AccessSites block does NOT mention Other (not a converted instance)',
    'at least 2 replace-to-Text edits in the plan (Edit1.Caption write+read)',
    'dry-run output has a Todos: block',
    'Todos block lists the verify-creator marker',
    'dry-run output has a CreatorSites: block',
    'CreatorSites block names the retyped ctor TOldEdit.Create -> TNewEdit.Create',
    'dry-run output has a ReemitNotes: block',
    'ReemitNotes block reports the synthesized intermediates',
    'the blanket divergence note is silent when every source resolved',
    'report blocks are blank-line separated',
    'no false creator TODO for ClassName',
    'exactly 1 verify-creator TODO marker in Todos: block (Create only, not ClassName)',
    'report mentions Edit1 instance',
    'MyForm.pas byte-unchanged after dry-run',
    'MyForm.dfm byte-unchanged after dry-run',
    'no .bak written',
    'no .dfm.bak written',
    'no .BCK1 written (dry-run)',
    'no recovery.txt written (dry-run)',
    'cast: dry-run exits 0',
    'cast: warns that the link was SKIPPED on the .pas side',
    'cast: warning names the cast (Round)',
    'cast: warning names the rule (Text <- Caption)',
    'cast: warning names the rule line number',
    'cast: ZERO replace-to-Text edits (rename refused, not half-applied)',
    'cast: the instance is still converted (Edit1 TOldEdit -> TNewEdit)',
    'cast: MyForm.pas byte-unchanged after dry-run',
    'json: exits 0',
    'json: output parses as JSON (no stray text on stdout)',
    'json: schema is apply/1',
    'json: mode is dry-run',
    'json: ok is true',
    'json: freshness.fresh is true',
    'json: edits_count is positive',
    'json: all six report arrays present',
    'json: resolved_defaults is present too (always, [] when empty)',
    'json: items.Count equals the sum of the six arrays',
    'json: every item has a real kind (no blank, no "?")',
    'json: every item field names one of the six arrays',
    'json: fixture has a TOldEdit.Create line to anchor against',
    'json: exactly one creator-verify item',
    'json: creator-verify item names instance Edit1',
    'json: creator-verify item carries from_type TOldEdit',
    'json: creator-verify item carries to_type TNewEdit',
    'json: creator-verify item anchors at the TOldEdit.Create line',
    'json: creator-verify item is reported in the todos field',
    'json: remainder subset is non-empty for this fixture',
    'json: cast run parses as JSON',
    'json: cast skip surfaces as a cast-not-applied item',
    'json: cast-not-applied is reported in the warnings field',
    'json: cast-not-applied carries the rules-file line number'
  ]);
  // IDS-END
  TDUnitX.RegisterTestFixture(TDLT4ds1bConvertApplyDryTest);

end.
