unit DLT.V300style.Colours;

/// <summary>The colour rules of 2.10 for forms and code on tests\lint-project\stylecolours.</summary>
/// <remarks>A control whose name starts with Ok must not be named by any rule. In code the comment `hit:rule` marks the line of a finding.
/// Category v300style.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Findings of the nine colour rules, and who reports a place.</summary>
  [TestFixture]
  [Category('v300style')]
  TDLTV300StyleTest = class
  strict private
    FWork: string;
    FApp: string;
    FStyled: string;
    function LintAll(const pProject, pRules, pConfig: string): string;
    class function NamesIn(const pJson, pRule: string): string; static;
    class function MessageOf(const pJson, pRule: string): string; static;
    class function LinesOf(const pJson, pUnit: string): string; static;
    class function MarkedIn(const pUnit: string): string; static;
  public
    /// <summary>Copies and indexes the projects once and runs lint-all with all colour rules.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>dfm-colour-half-pair without a VCL style: a fixed background or a fixed dark text alone, a panel with texts of Windows on it (also a check box, which never shows its own colours), a grid column, a
    /// TcxStyle in a data module, an editor of DevExpress whose Font.Color does not count. Silent: a style for backgrounds only, a group box a skin draws, both set, a middle tone, a colour that code sets,
    /// clRed, system colours only; a combo with csDropDownList and a grid with the default DrawingStyle, which do not show their Color.</summary>
    [Test]
    procedure HalfPair;
    /// <summary>dfm-colour-half-pair with a VCL style, as a dark style draws it: a panel without seClient, a label that is not transparent, an edit without seFont.
    /// A combo without seClient too. Silent: a classic grid, which takes both from the style; a memo without seClient, which then takes the text colour from its Font too, and a panel without both, a panel without a text of its own or of a control on it.</summary>
    [Test]
    procedure HalfPairStyled;
    /// <summary>dfm-colour-ignored-by-style reports a real colour the style never shows; white is no loss. Silent without a VCL style, and for the font of a panel
    /// that shows no text.</summary>
    [Test]
    procedure IgnoredByStyle;
    /// <summary>dfm-colour-pair-mixed reports clHighlight without clHighlightText. Silent: the right pair, and clWindowText on clBtnFace, which is the VCL default.</summary>
    [Test]
    procedure PairMixed;
    /// <summary>dfm-skin-differs reports another skin than that of the controller.</summary>
    [Test]
    procedure SkinDiffers;
    /// <summary>dfm-colour-fixed names the system colour for white and black. Silent: a line one pixel high, a text of a report, a yellow note with both colours, clRed, ErrorLabel.</summary>
    [Test]
    procedure ColourFixed;
    /// <summary>The option meaning_names adds words to those that allow a colour.</summary>
    [Test]
    procedure MeaningNamesOption;
    /// <summary>dfm-text-low-contrast wants 4.5 : 1 when the form fixes both colours. Silent: 3.0 : 1 in large text, a disabled control,
    /// a TcxStyle with the same colour twice, which hides the text on purpose, a TcxStyle for the indicator, which has no text, and a panel whose caption is still its own name or is not shown.</summary>
    [Test]
    procedure ContrastOfNormalText;
    /// <summary>A program that sets its VCL style in code (TStyleManager.TrySetStyle), without one in the project options, counts as styled. The same program with
    /// a TrySetStyle of another class does not.</summary>
    /// <param name="pProject">The project of the fixture.</param>
    /// <param name="pIgnored">What dfm-colour-ignored-by-style names.</param>
    /// <param name="pPaints">How often paint-colour-not-styled speaks.</param>
    [Test]
    [TestCase('Styled', 'coded,LostColour,1')]
    [TestCase('Plain', 'plain,,0')]
    procedure StyleSetInCode(const pProject, pIgnored: string; pPaints: Integer);
    /// <summary>Every line of uCode.pas and uPaint.pas with a `hit:` comment has exactly that finding, no other line has one.</summary>
    [Test]
    procedure Code;
    /// <summary>No control and no code line is named by two rules, with component-hardcoded-color switched on too.</summary>
    [Test]
    procedure OnePlaceOneRule;
    /// <summary>The seven new rules are of the category visual; only dfm-colour-half-pair is ON; dfm-text-low-contrast is ON too.</summary>
    [Test]
    procedure VisualAndDefaults;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA = 'v300style';
  FIXTURE = 'tests\lint-project\stylecolours';
  RULE_HALF = 'dfm-colour-half-pair';
  RULE_MIXED = 'dfm-colour-pair-mixed';
  RULE_IGNORED = 'dfm-colour-ignored-by-style';
  RULE_SKIN = 'dfm-skin-differs';
  RULE_FIXED = 'dfm-colour-fixed';
  RULE_CONTRAST = 'dfm-text-low-contrast';
  RULE_CODE = 'colour-fixed-in-code';
  RULE_PAINT = 'paint-colour-half-pair';
  RULE_PAINT_SYSTEM = 'paint-colour-not-styled';
  RULE_NUMBER = 'component-hardcoded-color';
  NEW_RULES: array[0..6] of string = (RULE_HALF, RULE_MIXED, RULE_IGNORED, RULE_SKIN, RULE_CODE, RULE_PAINT, RULE_PAINT_SYSTEM);
  ALL_RULES: array[0..9] of string = (RULE_HALF, RULE_MIXED, RULE_IGNORED, RULE_SKIN, RULE_CODE, RULE_PAINT, RULE_PAINT_SYSTEM, RULE_FIXED, RULE_CONTRAST,
    RULE_NUMBER);
  LIBRARY_NAME = 'lib';
  APP = 'app';
  STYLED = 'styled';
  CODED = 'coded';
  PLAIN = 'plain';
  NO_OPTIONS = '{}';
  CONTROL_NAME = '\b(Hit|Ok|Low|Lost|Error)[A-Z]\w*';

function TDLTV300StyleTest.LintAll(const pProject, pRules, pConfig: string): string;
begin
  var Config:= TPath.Combine(FWork, 'config.json');
  TFile.WriteAllText(Config, pConfig, TEncoding.ASCII);
  var Arguments: TArray<string>:= ['lint-all', '--quiet', '--db', TPath.Combine(FWork, pProject + '.sqlite'), '--json', '--config', Config,
    '--rules-dir', TDLPaths.Repo('rules'), '--library-db', TPath.Combine(FWork, LIBRARY_NAME + '.sqlite')];
  if pRules <> '' then
    Arguments:= Arguments + ['--enable', pRules];
  Result:= TDLEngine.Run(Arguments, FWork).StdOut;
end;

procedure TDLTV300StyleTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  for var Project in [LIBRARY_NAME, APP, STYLED, CODED, PLAIN] do
    TDLEngine.Run(['index', TPath.Combine(FWork, 'src\' + Project), '--db', TPath.Combine(FWork, Project + '.sqlite')], FWork);
  FApp:= LintAll(APP, string.Join(',', ALL_RULES), NO_OPTIONS);
  FStyled:= LintAll(STYLED, string.Join(',', ALL_RULES), NO_OPTIONS);
end;

procedure TDLTV300StyleTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

class function TDLTV300StyleTest.MessageOf(const pJson, pRule: string): string;
begin
  Result:= '';
  var Doc:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed');
    for var Item in TJSONArray(Doc) do
      if Item.GetValue<string>('rule', '') = pRule then
        Result:= Result + Item.GetValue<string>('message', '') + sLineBreak;
  finally
    Doc.Free;
  end;
end;

{ The controls the messages of a rule name, sorted. }
class function TDLTV300StyleTest.NamesIn(const pJson, pRule: string): string;
begin
  var Names:= TList<string>.Create;
  try
    for var Match in TRegEx.Matches(MessageOf(pJson, pRule), CONTROL_NAME) do
      Names.Add(Match.Value);
    Names.Sort;
    Result:= string.Join(' ', Names.ToArray);
  finally
    Names.Free;
  end;
end;

{ `12:rule 15:rule` for one unit, in the order of the lines. }
class function TDLTV300StyleTest.LinesOf(const pJson, pUnit: string): string;
begin
  var Lines:= TList<string>.Create;
  var Doc:= TJSONObject.ParseJSONValue(pJson);
  try
    for var Item in TJSONArray(Doc) do
      if TArray.Contains<string>(ALL_RULES, Item.GetValue<string>('rule', '')) and Item.GetValue<string>('file_path', '').EndsWith(pUnit, True) then
        Lines.Add(Format('%.4d:%s', [Item.GetValue<Integer>('start_line', 0), Item.GetValue<string>('rule', '')]));
    Lines.Sort;
    Result:= string.Join(' ', Lines.ToArray);
  finally
    Doc.Free;
    Lines.Free;
  end;
end;

class function TDLTV300StyleTest.MarkedIn(const pUnit: string): string;
begin
  var Found: TArray<string>:= nil;
  var Lines:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + pUnit));
  var Marks:= TRegEx.Create('\{ hit:([\w-]+) \}');
  for var I:= 0 to High(Lines) do
  begin
    var Mark:= Marks.Match(Lines[I]);
    if Mark.Success then
      Found:= Found + [Format('%.4d:%s', [I + 1, Mark.Groups[1].Value])];
  end;
  Result:= string.Join(' ', Found);
end;

procedure TDLTV300StyleTest.HalfPair;
begin
  // positive-control: dfm-colour-half-pair
  Assert.AreEqual('HitBack HitCells HitChecks HitCombo HitEditor HitGrid HitStyle HitStyleText HitSurface HitText', NamesIn(FApp, RULE_HALF));
  Assert.Contains(MessageOf(FApp, RULE_HALF), 'GridForm: 1 colour(s)', 'the column with both colours does not count');
end;

procedure TDLTV300StyleTest.HalfPairStyled;
begin
  Assert.AreEqual('HitCombo HitLabel HitNoFont HitPanel', NamesIn(FStyled, RULE_HALF));
  Assert.Contains(MessageOf(FStyled, RULE_HALF), '4 colour(s)', 'HitBox is the fourth, a message names three');
end;

procedure TDLTV300StyleTest.IgnoredByStyle;
begin
  // positive-control: dfm-colour-ignored-by-style
  Assert.AreEqual('LostCells LostColour', NamesIn(FStyled, RULE_IGNORED));
  Assert.AreEqual('', NamesIn(FApp, RULE_IGNORED));
end;

procedure TDLTV300StyleTest.PairMixed;
begin
  // positive-control: dfm-colour-pair-mixed
  Assert.AreEqual('HitHighlight', NamesIn(FApp, RULE_MIXED));
end;

procedure TDLTV300StyleTest.SkinDiffers;
begin
  // positive-control: dfm-skin-differs
  Assert.AreEqual('HitSkin', NamesIn(FApp, RULE_SKIN));
end;

procedure TDLTV300StyleTest.ColourFixed;
begin
  Assert.AreEqual('HitBlack HitPlain HitWhite HitWhite', NamesIn(FApp, RULE_FIXED));
  Assert.Contains(MessageOf(FApp, RULE_FIXED), 'HitWhite.Color = clWhite, better clWindow');
  Assert.AreEqual('', NamesIn(FStyled, RULE_FIXED), 'a style does not show the white');
end;

procedure TDLTV300StyleTest.MeaningNamesOption;
begin
  Assert.AreEqual('HitPlain HitWhite HitWhite', NamesIn(LintAll(APP, RULE_FIXED + ',' + RULE_CONTRAST, '{"params":{"dfm-colour-fixed":{"meaning_names":"HitBlack, other"}}}'), RULE_FIXED));
end;

procedure TDLTV300StyleTest.ContrastOfNormalText;
begin
  Assert.AreEqual('HitCaption HitFaint LowStyle', NamesIn(FApp, RULE_CONTRAST));
end;

procedure TDLTV300StyleTest.StyleSetInCode(const pProject, pIgnored: string; pPaints: Integer);
begin
  var Json:= LintAll(pProject, string.Join(',', ALL_RULES), NO_OPTIONS);
  Assert.AreEqual(pIgnored, NamesIn(Json, RULE_IGNORED));
  Assert.AreEqual(pPaints, LinesOf(Json, 'uView.pas').CountChar(':'));
end;

procedure TDLTV300StyleTest.Code;
begin
  // positive-control: colour-fixed-in-code
  // positive-control: paint-colour-half-pair
  // positive-control: paint-colour-not-styled
  Assert.AreEqual(MarkedIn('app\uCode.pas'), LinesOf(FApp, 'uCode.pas'));
  Assert.AreEqual(MarkedIn('styled\uPaint.pas'), LinesOf(FStyled, 'uPaint.pas'));
end;

procedure TDLTV300StyleTest.OnePlaceOneRule;
begin
  var Names:= TRegEx.Create('\w+');
  var Owner:= TDictionary<string, string>.Create;
  try
    for var Json in [FApp, FStyled] do
      for var Rule in ALL_RULES do
        for var Match in Names.Matches(NamesIn(Json, Rule)) do
        begin
          var Other: string;
          Assert.IsFalse(Owner.TryGetValue(Match.Value, Other) and (Other <> Rule), Match.Value + ': ' + Other + ' and ' + Rule);
          Owner.AddOrSetValue(Match.Value, Rule);
        end;
    Assert.IsTrue(Owner.Count > 10, 'controls named: ' + Owner.Count.ToString);
  finally
    Owner.Free;
  end;
end;

procedure TDLTV300StyleTest.VisualAndDefaults;
begin
  var Doc:= TJSONObject.ParseJSONValue(TDLEngine.Run(['rules', '--json', '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut);
  try
    var Rows: TJSONArray:= if Doc is TJSONArray then TJSONArray(Doc) else (Doc as TJSONObject).GetValue<TJSONArray>('rules');
    var Found:= 0;
    for var Row in Rows do
      if TArray.Contains<string>(NEW_RULES, Row.GetValue<string>('id', '')) then
      begin
        Inc(Found);
        Assert.AreEqual('visual', Row.GetValue<string>('category', ''));
      end;
    Assert.AreEqual(Integer(Length(NEW_RULES)), Found, 'rows of rules --json');
  finally
    Doc.Free;
  end;
  var Plain:= LintAll(APP, '', NO_OPTIONS) + LintAll(STYLED, '', NO_OPTIONS);
  for var Rule in NEW_RULES do
    Assert.AreEqual(Rule = RULE_HALF, Plain.Contains('"' + Rule + '"'), Rule);
  Assert.IsTrue(Plain.Contains('"' + RULE_CONTRAST + '"'), RULE_CONTRAST);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV300StyleTest);

end.