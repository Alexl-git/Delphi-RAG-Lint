unit DLT.T2c4.OnlyType;

/// <summary>`convert-apply --only-type` converts only instances of the named From types (case-insensitive, nested ones
/// included), reports only_unmatched, is exclusive with `--only` (exit 2), is advertised by `info --json`, writes only the
/// matching instances with `--apply`, and matches an instance name in a UTF-8+BOM .dfm at its own encoding.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_only_type.ps1 (11 checks -> 11 tests, same expectations; fixture
/// written fresh into a scratch folder). The runs happen once, in order, in the fixture set-up (T8 `--apply` mutates the
/// .dfm last). Category t2c4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_apply_only_type.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c4')]
  TDLT2c4OnlyTypeTest = class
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
    procedure OnlyTypeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2a1;

const
  LIB_T = 'unit LibT;'#10#10'interface'#10#10'uses'#10'  Classes;'#10#10'type'#10'  TSrcBtn = class(TPersistent)'#10'  private'#10'    FCaption: string;'#10'  published'#10 +
    '    property Caption: string read FCaption write FCaption;'#10'  end;'#10#10'  TSrcLbl = class(TPersistent)'#10'  private'#10'    FCaption: string;'#10'  published'#10 +
    '    property Caption: string read FCaption write FCaption;'#10'  end;'#10#10'  TDstBtn = class(TSrcBtn);'#10'  TDstLbl = class(TSrcLbl);'#10#10'implementation'#10#10'end.'#10;
  FORM_PAS = 'unit TForm1;'#10#10'interface'#10#10'uses'#10'  Classes, LibT;'#10#10'type'#10'  TTForm1 = class(TComponent)'#10'    btnOne: TSrcBtn;'#10'    btnTwo: TSrcBtn;'#10 +
    '    lblOne: TSrcLbl;'#10'    btnIn: TSrcBtn;'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10;
  FORM_DFM = 'object TForm1: TTForm1'#10'  object btnOne: TSrcBtn'#10'    Caption = ''One'''#10'  end'#10'  object btnTwo: TSrcBtn'#10'    Caption = ''Two'''#10'  end'#10 +
    '  object lblOne: TSrcLbl'#10'    Caption = ''L'''#10'  end'#10'  object pnl: TComponent'#10'    object btnIn: TSrcBtn'#10'      Caption = ''In'''#10'    end'#10'  end'#10'end'#10;
  RULES = '#convert TSrcBtn -> TDstBtn'#10'#link Caption <- Caption'#10'#convert TSrcLbl -> TDstLbl'#10'#link Caption <- Caption'#10;
  UE = #$00DC;

procedure TDLT2c4OnlyTypeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2c4onlytype');
  try
    Fx.Put('LibT.pas', LIB_T);
    Fx.Put('TForm1.pas', FORM_PAS);
    Fx.Put('TForm1.dfm', FORM_DFM);
    Fx.Put('two.rules', RULES);
    Fx.Index;
    FRec.Add('V', TFile.Exists(Fx.Db));
    var U1: string:= Fx.P('TForm1.pas');
    var R: TC4Res:= Fx.Apply(U1, Fx.P('two.rules'), ['--format', 'json']);
    FRec.Add('C0', (R.Code = 0) and (R.J <> nil) and (C4Len(R.J, 'converted') = 4), R.Out);  // dl:ok magic-literal@30a4 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
    R:= Fx.Apply(U1, Fx.P('two.rules'), ['--format', 'json', '--only-type', 'TSrcLbl']);
    var Conv: TArray<string>:= C4Strs(R.J, 'converted');
    FRec.Add('T1', (R.Code = 0) and (R.J <> nil) and (Length(Conv) = 1) and C4Rx(Conv[0], 'lblOne') and (C4Len(R.J, 'only_unmatched') = 0), R.Out);
    R:= Fx.Apply(U1, Fx.P('two.rules'), ['--format', 'json', '--only-type', 'TSrcBtn']);
    var NLbl, NIn: Integer;
    NLbl:= 0;
    NIn:= 0;
    for var S: string in C4Strs(R.J, 'converted') do
    begin
      if C4Rx(S, 'lblOne') then
        Inc(NLbl);
      if C4Rx(S, 'btnIn') then
        Inc(NIn);
    end;
    FRec.Add('T2', (R.Code = 0) and (R.J <> nil) and (C4Len(R.J, 'converted') = 3) and (NLbl = 0) and (NIn = 1), R.Out);  // dl:ok magic-literal@f080 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
    R:= Fx.Apply(U1, Fx.P('two.rules'), ['--format', 'json', '--only-type', 'tsrclbl,TSrcBtn']);
    FRec.Add('T3', (R.Code = 0) and (R.J <> nil) and (C4Len(R.J, 'converted') = 4), R.Out);  // dl:ok magic-literal@ceda -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
    R:= Fx.Apply(U1, Fx.P('two.rules'), ['--format', 'json', '--only-type', 'TNoSuch']);
    FRec.Add('T4', (R.Code = 1) and (R.J <> nil) and (C4Len(R.J, 'converted') = 0) and (string.Join(',', C4Strs(R.J, 'only_unmatched')) = 'TNoSuch'), R.Out);
    R:= Fx.Apply(U1, Fx.P('two.rules'), ['--format', 'json', '--only-type', 'TSrcLbl,TNoSuch']);
    FRec.Add('T5', (R.Code = 0) and (R.J <> nil) and (C4Len(R.J, 'converted') = 1) and (string.Join(',', C4Strs(R.J, 'only_unmatched')) = 'TNoSuch'), R.Out);
    R:= Fx.Apply(U1, Fx.P('two.rules'), ['--format', 'json', '--only-type', 'TSrcLbl', '--only', 'btnOne']);
    FRec.Add('T6', R.Code = 2, R.Out);
    R:= Fx.Run(['info', '--json']);
    FRec.Add('T7', (R.J <> nil) and C4IsTrue(R.J, 'capabilities.only_type'));
    R:= Fx.Apply(U1, Fx.P('two.rules'), ['--format', 'json', '--only-type', 'TSrcLbl', '--apply']);
    var Dfm: string:= Fx.Text('TForm1.dfm');
    FRec.Add('T8', (R.Code = 0) and C4Rx(Dfm, 'lblOne: TDstLbl') and C4Rx(Dfm, 'btnOne: TSrcBtn') and C4Rx(Dfm, 'btnIn: TSrcBtn') and C4Rx(Dfm, 'btnTwo: TSrcBtn'), Dfm);
    // ---- E1 (146 c2): the .dfm is read at its own encoding, not as ANSI (UTF-8 + BOM, non-ASCII instance name)
    var Enc: TEncoding:= TUTF8Encoding.Create(True);
    try
      TFile.WriteAllText(Fx.P('U8Form.pas'), ('unit U8Form;'#10#10'interface'#10#10'uses'#10'  Classes, LibT;'#10#10'type'#10'  TU8Form = class(TComponent)'#10'    btn' + UE +
        'ber: TSrcBtn;'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10).Replace(#10, #13#10), Enc);
      TFile.WriteAllText(Fx.P('U8Form.dfm'), ('object U8Form: TU8Form'#10'  object btn' + UE + 'ber: TSrcBtn'#10'    Caption = ''Gr' + UE + 'n'''#10'  end'#10'end'#10).Replace(#10, #13#10), Enc);
    finally
      Enc.Free;
    end;
    Fx.Index;
    R:= Fx.Apply(Fx.P('U8Form.pas'), Fx.P('two.rules'), ['--format', 'json', '--only', 'btn' + UE + 'ber']);
    // Only the NAME MATCH is asserted (the dfm extractor cuts a non-ASCII identifier at the first non-ASCII letter).
    FRec.Add('E1a', (R.J <> nil) and (C4Len(R.J, 'only_matched') = 1) and (C4Len(R.J, 'only_unmatched') = 0), R.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2c4OnlyTypeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2c4OnlyTypeTest.OnlyTypeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('OnlyTypeCheck', ['V', 'C0', 'T1', 'T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'T8', 'E1a']);
  TDUnitX.RegisterTestFixture(TDLT2c4OnlyTypeTest);

end.
