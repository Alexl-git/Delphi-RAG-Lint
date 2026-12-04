unit DLT.T2c4.Unlinked;

/// <summary>`convert-apply` reports every source property no #link carries: a Warnings block with one row per source type
/// and property ("dropped on N of M converted instance"), sorted, naming #ignore; JSON counters, unlinked[] rows and
/// unlinked-source-property items; `--no-warn-unlinked` silences the text and the items but keeps the counters;
/// an `#ignore` removes its row.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_unlinked.ps1 (30 checks -> 30 tests, same expectations; the fixture is
/// written fresh into a scratch folder, the unit is passed by its relative name from the fixture folder and only stdout is
/// read, as the runner does). The runs happen once, in order, in the fixture set-up. Category t2c4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_apply_unlinked.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c4')]
  TDLT2c4UnlinkedTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes and indexes the fixture and runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure UnlinkedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T2a1;

const
  OLD_UNIT = '''
    unit OldUnit;

    interface

    uses
      Classes;

    type
      TOldEdit = class(TComponent)
      private
        FCaption: string;
        FStyle: Integer;
        FHint: string;
      published
        property Caption: string read FCaption write FCaption;
        property Style: Integer read FStyle write FStyle;
        property Hint: string read FHint write FHint;
      end;

      TOldBtn = class(TComponent)
      private
        FCaption: string;
        FStyle: Integer;
      published
        property Caption: string read FCaption write FCaption;
        property Style: Integer read FStyle write FStyle;
      end;

    implementation

    end.
    ''';
  NEW_UNIT = '''
    unit NewUnit;

    interface

    uses
      Classes;

    type
      TNewEdit = class(TComponent)
      private
        FText: string;
      published
        property Text: string read FText write FText;
      end;

      TNewBtn = class(TComponent)
      private
        FText: string;
      published
        property Text: string read FText write FText;
      end;

    implementation

    end.
    ''';
  FORM_PAS = '''
    unit UForm;

    interface

    uses
      Classes, OldUnit;

    type
      TUForm = class(TForm)
        Edit1: TOldEdit;
        Edit2: TOldEdit;
        Edit3: TOldEdit;
        Btn1: TOldBtn;
        Btn2: TOldBtn;
      end;

    implementation

    {$R *.dfm}

    end.
    ''';
  FORM_DFM = '''
    object UForm: TUForm
      object Edit1: TOldEdit
        Caption = 'One'
        Style = 7
      end
      object Edit2: TOldEdit
        Caption = 'Two'
      end
      object Edit3: TOldEdit
        Caption = 'Three'
        Hint = 'h'
      end
      object Btn1: TOldBtn
        Caption = 'B1'
        Style = 1
      end
      object Btn2: TOldBtn
        Caption = 'B2'
        Style = 2
      end
    end
    ''';
  RULES = '''
    #convert TOldEdit -> TNewEdit, NewUnit
    #link Text <- Caption
    #convert TOldBtn -> TNewBtn, NewUnit
    #link Text <- Caption
    ''';
  RULES_IGNORE = '''
    #convert TOldEdit -> TNewEdit, NewUnit
    #link Text <- Caption
    #ignore Hint
    #convert TOldBtn -> TNewBtn, NewUnit
    #link Text <- Caption
    ''';

procedure TDLT2c4UnlinkedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2c4unlinked');
  try
    Fx.Put('fixture\OldUnit.pas', OLD_UNIT);
    Fx.Put('fixture\NewUnit.pas', NEW_UNIT);
    Fx.Put('fixture\UForm.pas', FORM_PAS);
    Fx.Put('fixture\UForm.dfm', FORM_DFM);
    Fx.Put('rules.txt', RULES);
    Fx.Put('rules-ignore.txt', RULES_IGNORE);
    var Db: string:= Fx.P('unlinked.sqlite');
    var R: TC4Res:= Fx.Index(Fx.P('fixture'), Db);
    FRec.Add('idx', R.Code = 0, R.Out);
    // stdout only: the engine's stale-index note is stderr and would interleave INTO a json document
    Fx.OutOnly:= True;
    Fx.Cwd:= Fx.P('fixture');
    var Rules: string:= Fx.P('rules.txt');
    R:= Fx.Run(['convert-apply', '--unit', 'UForm.pas', '--rules', Rules, '--db', Db]);
    FRec.Add('d_exit', R.Code = 0, 'exit=' + IntToStr(R.Code));
    var M: TMatch:= TRegEx.Match(R.Out, '(?m)^Warnings:([\s\S]*?)(\r?\n\r?\n|\z)');
    var Block: string:= (if M.Success then M.Groups[1].Value else '');
    FRec.Add('d_block', Block <> '', 'raw=' + R.Out);
    FRec.Add('d_btnstyle', C4Rx(Block, 'TOldBtn\.Style: .*dropped on 2 of 2 converted instance'), 'block=' + Block);
    FRec.Add('d_edstyle', C4Rx(Block, 'TOldEdit\.Style: .*dropped on 1 of 3 converted instance'), 'block=' + Block);
    FRec.Add('d_edhint', C4Rx(Block, 'TOldEdit\.Hint: .*dropped on 1 of 3 converted instance'), 'block=' + Block);
    var StyleRows: Integer:= TRegEx.Matches(Block, '(?m)^\s*\S+\.Style: no #link').Count;
    FRec.Add('d_rows', StyleRows = 2, 'rows=' + IntToStr(StyleRows));
    FRec.Add('d_ignore', C4Rx(Block, '#ignore Style'), 'block=' + Block);
    FRec.Add('d_nox', not C4Rx(R.Out, '\bx\d+\b'), 'raw=' + R.Out);
    var Order: string:= '';
    for var Mo: TMatch in TRegEx.Matches(Block, '(?m)^\s*(T\w+\.\w+): no #link') do
      Order:= Order + (if Order = '' then '' else ',') + Mo.Groups[1].Value;
    FRec.Add('d_order', SameText(Order, 'TOldBtn.Style,TOldEdit.Hint,TOldEdit.Style'), 'order=' + Order);

    // ---- json
    R:= Fx.Run(['convert-apply', '--unit', 'UForm.pas', '--rules', Rules, '--db', Db, '--format', 'json']);
    FRec.Add('j_exit', R.Code = 0, 'exit=' + IntToStr(R.Code));
    FRec.Add('j_parse', R.J <> nil, 'raw=' + R.Out);
    if R.J <> nil then
    begin
      FRec.Add('j_props', TT2a1.PathStr(R.J, 'unlinked_source_properties') = '3', 'got=' + TT2a1.PathStr(R.J, 'unlinked_source_properties'));
      FRec.Add('j_sites', TT2a1.PathStr(R.J, 'unlinked_source_property_sites') = '4', 'got=' + TT2a1.PathStr(R.J, 'unlinked_source_property_sites'));
      FRec.Add('j_len', C4Len(R.J, 'unlinked') = 3, 'got=' + IntToStr(C4Len(R.J, 'unlinked')));  // dl:ok magic-literal@a405 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
      var Btn, BtnOk, Edt, EdtOk: Integer;
      Btn:= 0;
      BtnOk:= 0;
      Edt:= 0;
      EdtOk:= 0;
      for var It: TJSONObject in C4Objs(R.J, 'unlinked') do
      begin
        if SameText(C4Str(It, 'from_type'), 'TOldBtn') and SameText(C4Str(It, 'path'), 'Style') then
        begin
          Inc(Btn);
          if (C4Int(It, 'sites') = 2) and (C4Int(It, 'instances') = 2) then
            Inc(BtnOk);
        end;
        if SameText(C4Str(It, 'from_type'), 'TOldEdit') and SameText(C4Str(It, 'path'), 'Style') then
        begin
          Inc(Edt);
          if (C4Int(It, 'sites') = 1) and (C4Int(It, 'instances') = 3) then  // dl:ok magic-literal@4560 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
            Inc(EdtOk);
        end;
      end;
      FRec.Add('j_btn', (Btn = 1) and (BtnOk = 1), R.Out);
      FRec.Add('j_edt', (Edt = 1) and (EdtOk = 1), R.Out);
      var Kinds: TArray<TJSONObject>:= C4Kinds(R.J, 'unlinked-source-property');
      var Warn, Struct: Integer;
      Warn:= 0;
      Struct:= 0;
      for var It: TJSONObject in Kinds do
      begin
        if SameText(C4Str(It, 'field'), 'warnings') then
          Inc(Warn);
        if (C4Str(It, 'from_type') <> '') and (C4Str(It, 'path') <> '') then
          Inc(Struct);
      end;
      FRec.Add('j_items', (Length(Kinds) = 3) and (Warn = 3), 'n=' + IntToStr(Length(Kinds)));  // dl:ok magic-literal@f4ba -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
      FRec.Add('j_struct', Struct = 3, R.Out);  // dl:ok magic-literal@8591 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
      // Invariant 1 survives: items = sum of the six arrays (unlinked[] is OUTSIDE it)
      var Sum: Integer:= C4Len(R.J, 'converted') + C4Len(R.J, 'access_sites') + C4Len(R.J, 'creator_sites') + C4Len(R.J, 'todos') +
        C4Len(R.J, 'reemit_notes') + C4Len(R.J, 'warnings');
      FRec.Add('j_sum', C4Len(R.J, 'items') = Sum, 'items=' + IntToStr(C4Len(R.J, 'items')) + ' sum=' + IntToStr(Sum));
    end;

    // ---- --no-warn-unlinked
    R:= Fx.Run(['convert-apply', '--unit', 'UForm.pas', '--rules', Rules, '--db', Db, '--no-warn-unlinked']);
    FRec.Add('q_exit', R.Code = 0, 'exit=' + IntToStr(R.Code));
    FRec.Add('q_nowarn', not C4Rx(R.Out, 'no #link carries it'), 'raw=' + R.Out);
    R:= Fx.Run(['convert-apply', '--unit', 'UForm.pas', '--rules', Rules, '--db', Db, '--no-warn-unlinked', '--format', 'json']);
    FRec.Add('qj_parse', R.J <> nil, 'raw=' + R.Out);
    if R.J <> nil then
    begin
      FRec.Add('qj_counts', (TT2a1.PathStr(R.J, 'unlinked_source_properties') = '3') and (TT2a1.PathStr(R.J, 'unlinked_source_property_sites') = '4'), R.Out);
      FRec.Add('qj_len', C4Len(R.J, 'unlinked') = 3, R.Out);  // dl:ok magic-literal@4e4a -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
      FRec.Add('qj_noitem', Length(C4Kinds(R.J, 'unlinked-source-property')) = 0);
    end;

    // ---- #ignore
    R:= Fx.Run(['convert-apply', '--unit', 'UForm.pas', '--rules', Fx.P('rules-ignore.txt'), '--db', Db, '--format', 'json']);
    FRec.Add('g_parse', R.J <> nil, 'raw=' + R.Out);
    if R.J <> nil then
    begin
      FRec.Add('g_counts', (TT2a1.PathStr(R.J, 'unlinked_source_properties') = '2') and (TT2a1.PathStr(R.J, 'unlinked_source_property_sites') = '3'), R.Out);
      var Hint, Style: Integer;
      Hint:= 0;
      Style:= 0;
      for var It: TJSONObject in C4Objs(R.J, 'unlinked') do
      begin
        if SameText(C4Str(It, 'path'), 'Hint') then
          Inc(Hint);
        if SameText(C4Str(It, 'path'), 'Style') then
          Inc(Style);
      end;
      FRec.Add('g_nohint', Hint = 0, R.Out);
      FRec.Add('g_style', Style = 2, R.Out);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT2c4UnlinkedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2c4UnlinkedTest.UnlinkedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('UnlinkedCheck', ['idx', 'd_exit', 'd_block', 'd_btnstyle', 'd_edstyle', 'd_edhint', 'd_rows', 'd_ignore', 'd_nox', 'd_order',
    'j_exit', 'j_parse', 'j_props', 'j_sites', 'j_len', 'j_btn', 'j_edt', 'j_items', 'j_struct', 'j_sum', 'q_exit', 'q_nowarn',
    'qj_parse', 'qj_counts', 'qj_len', 'qj_noitem', 'g_parse', 'g_counts', 'g_nohint', 'g_style']);
  TDUnitX.RegisterTestFixture(TDLT2c4UnlinkedTest);

end.