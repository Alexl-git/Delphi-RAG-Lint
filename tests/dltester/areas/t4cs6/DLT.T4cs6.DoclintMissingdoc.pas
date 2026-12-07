unit DLT.T4cs6.DoclintMissingdoc;

/// <summary>Twin of run_v1511_DOCLINT_missingdoc.ps1 (1.51.1 DOCLINT R2, R7, B20): missing-doc skips the Get/Set of a documented property, an override and a dfm-bound handler (with positive controls: an undocumented plain method, the Get of an undocumented property, a same-named handler in a unit without a dfm); grouped / var-prefixed param tags raise no doc-param-not-in-signature or doc-drift (control: a true orphan tag is still reported); an attribute argument above a parameterless method is not a param.</summary>
/// <remarks>11 runner checks -> 11 tests, 1:1 (ids = the runner Check names). The fixture is written by the twin exactly as the runner writes it; the engine is spawned (lint-all findings depend on fresh-process rule loading). Category t4cs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_DOCLINT_missingdoc.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs6')]
  TDLT4cs6DoclintMissingdocTest = class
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
    procedure T4cs6Doclint_Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4cs6.Common;

const
  ID_SANITY = 'SANITY: lint-all JSON parsed';
  ID_R2A_GET = 'R2a: GetDocd not missing-doc';
  ID_R2A_SET = 'R2a: SetDocd not missing-doc';
  ID_R2A_BARE = 'R2a+ (1.62 FP-DOC): GetBare of an undocumented property is skipped, the property itself (line 25) still fires';
  ID_R2B = 'R2b: override Destroy not missing-doc';
  ID_R2_CTRL = 'R2+ CONTROL: PlainNoDoc still missing-doc';
  ID_R2C = 'R2c: dfm-bound btnGoClick not missing-doc';
  ID_R2C_CTRL = 'R2c+ CONTROL: same-named handler in an unrelated unit (no .dfm) still missing-doc';
  ID_R7 = 'R7: grouped / var-prefixed tags raise nothing';
  ID_R7_CTRL = 'R7+ CONTROL: true orphan AGone still an error';
  ID_B20 = 'B20: attribute argument is not a param';
  LINE_GETDOCD = 16;
  LINE_SETDOCD = 17;
  LINE_GETBARE = 18;
  LINE_DESTROY = 20;
  LINE_PLAIN = 21;
  LINE_HANDLER = 22;
  LINE_BARE_PROP = 25;
  LINE_OTHER_HANDLER = 8;

procedure TDLT4cs6DoclintMissingdocTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs6doclint');
  try
    Fx.Put('doclint1511.pas', TT4cs6.Src([
      'unit doclint1511;', '', 'interface', '', 'type',
      '  /// <summary>Base.</summary>',
      '  TBase = class',
      '  public',
      '    /// <summary>Releases.</summary>',
      '    destructor Destroy; override;',
      '  end;', '',
      '  /// <summary>Holder.</summary>',
      '  THolder = class(TBase)',
      '  public',
      '    function GetDocd: Integer;',
      '    procedure SetDocd(const Value: Integer);',
      '    function GetBare: Integer;',
      '  public',
      '    destructor Destroy; override;',
      '    procedure PlainNoDoc;',
      '    procedure btnGoClick(Sender: TObject);',
      '    /// <summary>The documented value.</summary>',
      '    property Docd: Integer read GetDocd write SetDocd;',
      '    property Bare: Integer read GetBare;',
      '  end;', '',
      '/// <summary>Position of a word.</summary>',
      '/// <param name="N"> (cardinal) </param>',
      '/// <param name="S, WordDelims"> (string) </param>',
      '/// <param name="var Pos"> (cardinal) </param>',
      'function WordPosition(const N: cardinal; const S, WordDelims: string; var Pos: cardinal): Boolean;', '',
      '/// <summary>Cell value.</summary>',
      '/// <param name="AView"> (view) </param>',
      '/// <param name="AGone"> (gone) </param>',
      'function CellValue(AView: Integer): Double;', '',
      'type', '  TFx = class', '  public',
      '    /// <summary>Attribute argument is not a parameter.</summary>',
      '    [Test] [Ignore(''awaits Task 4 reader (doc section 8)'')]',
      '    procedure StoredLayout;', '  end;', '',
      'implementation', '',
      'destructor TBase.Destroy;', 'begin', 'end;', '',
      'function THolder.GetDocd: Integer;', 'begin', '  Result:= 0;', 'end;', '',
      'procedure THolder.SetDocd(const Value: Integer);', 'begin', 'end;', '',
      'function THolder.GetBare: Integer;', 'begin', '  Result:= 0;', 'end;', '',
      'destructor THolder.Destroy;', 'begin', 'end;', '',
      'procedure THolder.PlainNoDoc;', 'begin', 'end;', '',
      'procedure THolder.btnGoClick(Sender: TObject);', 'begin', 'end;', '',
      'function WordPosition(const N: cardinal; const S, WordDelims: string; var Pos: cardinal): Boolean;', 'begin', '  Result:= True;', 'end;', '',
      'function CellValue(AView: Integer): Double;', 'begin', '  Result:= 0;', 'end;', '',
      'procedure TFx.StoredLayout;', 'begin', 'end;', '', 'end.']));
    Fx.Put('doclint1511b.pas', TT4cs6.Src([
      'unit doclint1511b;', '', 'interface', 'type', '  /// <summary>Other.</summary>', '  TOther = class', '  public',
      '    procedure btnGoClick(Sender: TObject);', '  end;', '', 'implementation', '',
      'procedure TOther.btnGoClick(Sender: TObject);', 'begin', 'end;', '', 'end.']));
    Fx.Put('doclint1511.dfm', TT4cs6.Src(['object Holder: THolder', '  OnClick = btnGoClick', 'end']));
    TT3.Go(Fx, ['index', Fx.Work, '--db', Fx.P('doclint1511.sqlite'), '--library-db', 'none'], True);
    var Rows: TArray<TTwinFind>:= TTwinKit.FindsOf(TT3.Go(Fx, ['lint-all', '--db', Fx.P('doclint1511.sqlite'), '--json',
      '--enable', 'missing-doc', '--library-db', 'none'], True).StdOut);
    var Md: TArray<Integer>:= TT4cs6.Lines(Rows, 'missing-doc');
    FRec.Add(ID_SANITY, Length(Rows) >= 1, 'no findings parsed');
    FRec.Add(ID_R2A_GET, not TT4cs6.Has(Md, LINE_GETDOCD), TT4cs6.Show(Md));
    FRec.Add(ID_R2A_SET, not TT4cs6.Has(Md, LINE_SETDOCD), TT4cs6.Show(Md));
    FRec.Add(ID_R2A_BARE, (not TT4cs6.Has(Md, LINE_GETBARE)) and TT4cs6.Has(Md, LINE_BARE_PROP), TT4cs6.Show(Md));
    FRec.Add(ID_R2B, not TT4cs6.Has(Md, LINE_DESTROY), TT4cs6.Show(Md));
    FRec.Add(ID_R2_CTRL, TT4cs6.Has(Md, LINE_PLAIN), TT4cs6.Show(Md));
    FRec.Add(ID_R2C, not TT4cs6.Has(Md, LINE_HANDLER), TT4cs6.Show(Md));
    var Other: TArray<Integer>:= TT4cs6.Lines(Rows, 'missing-doc', 'doclint1511b.pas');
    FRec.Add(ID_R2C_CTRL, TT4cs6.Has(Other, LINE_OTHER_HANDLER), TT4cs6.Show(Other));
    var R7: Integer:= 0;
    var Gone: Integer:= 0;
    var B20: Integer:= 0;
    for var F: TTwinFind in Rows do
    begin
      if (SameText(F.Rule, 'doc-param-not-in-signature') or SameText(F.Rule, 'doc-drift')) and TT4cs6.Rx(F.Msg, 'WordDelims|Pos|"S"') then
        Inc(R7);
      if SameText(F.Rule, 'doc-param-not-in-signature') and TT4cs6.Rx(F.Msg, 'AGone') then
        Inc(Gone);
      if SameText(F.Rule, 'doc-drift') and TT4cs6.Rx(F.Msg, 'Ignore|awaits') then
        Inc(B20);
    end;
    FRec.Add(ID_R7, R7 = 0, IntToStr(R7) + ' findings');
    FRec.Add(ID_R7_CTRL, Gone >= 1, 'no AGone finding');
    FRec.Add(ID_B20, B20 = 0, IntToStr(B20) + ' findings');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs6DoclintMissingdocTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs6DoclintMissingdocTest.T4cs6Doclint_Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs6Doclint_Check', [
    ID_SANITY,
    ID_R2A_GET,
    ID_R2A_SET,
    ID_R2A_BARE,
    ID_R2B,
    ID_R2_CTRL,
    ID_R2C,
    ID_R2C_CTRL,
    ID_R7,
    ID_R7_CTRL,
    ID_B20]);
  TDUnitX.RegisterTestFixture(TDLT4cs6DoclintMissingdocTest);

end.
