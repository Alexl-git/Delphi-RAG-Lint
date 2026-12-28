unit DLT.V300formv13.Ideas;

/// <summary>dfm-accelerator-twice, dfm-text-low-contrast, dfm-colour-fixed and dfm-mixed-fonts on tests\lint-project\visualideas.</summary>
/// <remarks>A control whose name starts with Hit takes part in a finding, one that starts with Ok must not. Category v300formv13.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Findings and messages of the four rules.</summary>
  [TestFixture]
  [Category('v300formv13')]
  TDLTV300VisualIdeasTest = class
  strict private
    FWork: string;
    FAll: string;
    function LintAll(const pRules: string): string;
    class function Reported(const pJson, pRule: string): string; static;
    function MessageOf(const pRule, pControl: string): string;
  public
    /// <summary>Copies and indexes the projects once and runs lint-all with the four rules.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>dfm-accelerator-twice reports two controls in different containers, a label with its FocusControl, and a control of the form
    /// against one of its ancestor. Silent: siblings, which dfm-conflicting-accelerator reports; a label without FocusControl; two ampersands;
    /// a caption that code sets; a container that code shows and hides; containers in one place; a hidden container; two
    /// pages, also of a notebook nobody knows.</summary>
    [Test]
    procedure AcceleratorTwice;
    /// <summary>The siblings that dfm-accelerator-twice leaves out are findings of dfm-conflicting-accelerator, and only those.</summary>
    [Test]
    procedure SiblingsBelongToTheOlderRule;
    /// <summary>dfm-text-low-contrast reports light text on the form, dark text on a dark panel, and an edit with two colours of its own.
    /// Silent: enough contrast, a colour that code sets, a picture behind the label, a caption without a letter, clNone, a panel whose colour a
    /// Windows theme may replace.</summary>
    [Test]
    procedure LowContrast;
    /// <summary>dfm-colour-fixed gives one finding for a form with a white edit, none for a form with system colours. More in area v300style.</summary>
    [Test]
    procedure ColourFixed;
    /// <summary>dfm-mixed-fonts gives one finding for a form with a second face. Silent: symbols, code in a fixed-pitch font, a larger title.</summary>
    [Test]
    procedure MixedFonts;
    /// <summary>The messages name the other control, the contrast and the colours, the counts, the faces.</summary>
    [Test]
    [TestCase('Letter', 'dfm-accelerator-twice|HitSaveSecond|Alt+S|HitSaveFirst', '|')]
    [TestCase('Heir', 'dfm-accelerator-twice|HitClear|Alt+C|BaseClose', '|')]
    [TestCase('Contrast', 'dfm-text-low-contrast|HitYellow|clYellow|clBtnFace', '|')]
    [TestCase('Colour', 'dfm-colour-fixed|ContrastForm|OkWhiteBox.Color = clWhite|clWindow', '|')]
    [TestCase('Fonts', 'dfm-mixed-fonts|MixedFonts|Times New Roman|OddLabel', '|')]
    procedure Messages(const pRule, pControl, pFirst, pSecond: string);
    /// <summary>All four rules are of the category visual; the letter rule and the contrast rule are ON, the others are OFF.</summary>
    [Test]
    procedure DefaultAndVisual;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA = 'v300formv13';
  FIXTURE = 'tests\lint-project\visualideas';
  RULE_LETTER = 'dfm-accelerator-twice';
  RULE_CONTRAST = 'dfm-text-low-contrast';
  RULE_COLOUR = 'dfm-colour-fixed';
  RULE_FONTS = 'dfm-mixed-fonts';
  RULE_SIBLINGS = 'dfm-conflicting-accelerator';
  ALL_RULES: array[0..3] of string = (RULE_LETTER, RULE_CONTRAST, RULE_COLOUR, RULE_FONTS);
  APP = 'app';
  LIBRARY_NAME = 'lib';
  SHOWN = 200;

function TDLTV300VisualIdeasTest.LintAll(const pRules: string): string;
begin
  var Arguments: TArray<string>:= ['lint-all', '--quiet', '--db', TPath.Combine(FWork, APP + '.sqlite'), '--json', '--config',
    TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules'), '--library-db', TPath.Combine(FWork, LIBRARY_NAME + '.sqlite')];
  if pRules <> '' then
    Arguments:= Arguments + ['--enable', pRules];
  Result:= TDLEngine.Run(Arguments, FWork).StdOut;
end;

procedure TDLTV300VisualIdeasTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  for var Project in [LIBRARY_NAME, APP] do
    TDLEngine.Run(['index', TPath.Combine(FWork, 'src\' + Project), '--db', TPath.Combine(FWork, Project + '.sqlite')], FWork);
  FAll:= LintAll(string.Join(',', ALL_RULES));
end;

procedure TDLTV300VisualIdeasTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ `uLetters.HitLabel uLetters.HitZoom`, sorted; a control that is reported twice stands there twice. }
class function TDLTV300VisualIdeasTest.Reported(const pJson, pRule: string): string;
begin
  var Doc:= TJSONObject.ParseJSONValue(pJson);
  var Names:= TList<string>.Create;
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson.Substring(0, SHOWN));
    for var Item in TJSONArray(Doc) do
      if Item.GetValue<string>('rule', '') = pRule then
        Names.Add(TPath.GetFileNameWithoutExtension(Item.GetValue<string>('file_path', '')) + '.' + Item.GetValue<string>('message', '').Split([' ', ':'])[0]);
    Names.Sort;
    Result:= string.Join(' ', Names.ToArray);
  finally
    Names.Free;
    Doc.Free;
  end;
end;

function TDLTV300VisualIdeasTest.MessageOf(const pRule, pControl: string): string;
begin
  Result:= '';
  var Doc:= TJSONObject.ParseJSONValue(FAll);
  try
    for var Item in TJSONArray(Doc) do
      if (Item.GetValue<string>('rule', '') = pRule) and (Item.GetValue<string>('message', '').Split([' ', ':'])[0] = pControl) then
        Exit(Item.GetValue<string>('message', ''));
  finally
    Doc.Free;
  end;
end;

procedure TDLTV300VisualIdeasTest.AcceleratorTwice;
begin
  // positive-control: dfm-accelerator-twice
  Assert.AreEqual('uLetterHeir.HitClear uLetters.HitSaveSecond uLetters.HitZoom', Reported(FAll, RULE_LETTER));
end;

procedure TDLTV300VisualIdeasTest.SiblingsBelongToTheOlderRule;
begin
  Assert.AreEqual('uLetters.OkSiblingB', Reported(FAll, RULE_SIBLINGS));
end;

procedure TDLTV300VisualIdeasTest.LowContrast;
begin
  // positive-control: dfm-text-low-contrast
  Assert.AreEqual('uContrast.HitBox uContrast.HitOnDark uContrast.HitYellow', Reported(FAll, RULE_CONTRAST));
end;

procedure TDLTV300VisualIdeasTest.ColourFixed;
begin
  // positive-control: dfm-colour-fixed
  Assert.AreEqual('uContrast.ContrastForm', Reported(FAll, RULE_COLOUR));
end;

procedure TDLTV300VisualIdeasTest.MixedFonts;
begin
  // positive-control: dfm-mixed-fonts
  Assert.AreEqual('uMixedFonts.MixedFonts', Reported(FAll, RULE_FONTS));
end;

procedure TDLTV300VisualIdeasTest.Messages(const pRule, pControl, pFirst, pSecond: string);
begin
  var Text:= MessageOf(pRule, pControl);
  Assert.Contains(Text, pFirst);
  Assert.Contains(Text, pSecond);
end;

procedure TDLTV300VisualIdeasTest.DefaultAndVisual;
begin
  var Plain:= LintAll('');
  for var Rule in ALL_RULES do
    Assert.AreEqual(if (Rule = RULE_LETTER) or (Rule = RULE_CONTRAST) then Reported(FAll, Rule) else '', Reported(Plain, Rule), Rule);
  Assert.AreNotEqual('', Reported(Plain, RULE_LETTER), 'on without a setting');
  var Doc:= TJSONObject.ParseJSONValue(TDLEngine.Run(['rules', '--json', '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut);
  try
    var Rows: TJSONArray:= if Doc is TJSONArray then TJSONArray(Doc) else (Doc as TJSONObject).GetValue<TJSONArray>('rules');
    var Found:= 0;
    for var Row in Rows do
      if TArray.Contains<string>(ALL_RULES, Row.GetValue<string>('id', '')) then
      begin
        Inc(Found);
        Assert.AreEqual('visual', Row.GetValue<string>('category', ''));
      end;
    Assert.AreEqual(Integer(Length(ALL_RULES)), Found, 'rows of rules --json');
  finally
    Doc.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV300VisualIdeasTest);

end.
