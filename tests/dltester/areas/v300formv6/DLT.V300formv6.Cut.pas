unit DLT.V300formv6.Cut;

/// <summary>dfm-text-cut and dfm-caption-cut on the projects of tests\lint-project\visualcut.</summary>
/// <remarks>A control whose name starts with Hit must be reported, one that starts with Ok must not. HitNamesake is in three forms: two are
/// reported, the one whose caption code sets is not. The margins of the controls are the rows of rules\visual-classes.json. Category v300formv6.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Findings and messages of the two rules.</summary>
  [TestFixture]
  [Category('v300formv6')]
  TDLTV300VisualCutTest = class
  strict private
    FWork: string;
    FAll: string;
    FStyled: string;
    function LintAll(const pProject, pRules: string): string;
    class function Reported(const pJson, pRule: string): string; static;
    function MessageOf(const pRule, pControl: string): string;
  public
    /// <summary>Copies and indexes the projects once and runs lint-all with both rules.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>dfm-text-cut reports a fixed label that is too narrow, loses a line or loses pixel rows, a static text, a cx label, and an
    /// AutoSize label that Align holds; an inherited label in the form that causes it. Silent: text that fits, AutoSize, trailing blanks, a
    /// place holder, a hidden parent or label, a font that is not installed or whose form is missing, a caption or font that code sets, with,
    /// a control handed to a routine, three dots, no letter, no width, turned text, the time of day, a binding, a cx label with the text in the middle
    /// (it draws over its margin) and one that breaks a long word, a class that draws in its own way. A form file that nobody can read
    /// does not stop the others.</summary>
    [Test]
    procedure TextCut;
    /// <summary>dfm-caption-cut reports buttons, check boxes, radio buttons and group boxes. Silent: a caption that fits, a picture on the
    /// button, a split button, a class whose margins nobody measured, a button that breaks a long word.</summary>
    [Test]
    procedure CaptionCut;
    /// <summary>A project with a TcxDefaultEditStyleController: a cx label without its own font is not judged, one with a font is.</summary>
    [Test]
    procedure DefaultStyleController;
    /// <summary>The message says what is lost in pixels or lines, the font, fixed size or AutoSize, and the cause.</summary>
    [Test]
    [TestCase('Width', 'HitWidth|HitWidth (TLabel, fixed size): the text ''Customer number of the last order'' is |has room for 60 px|Font: Tahoma 8. Cause: text length.', '|')]
    [TestCase('Lines', 'HitLines|fixed size|of the lines cannot be read|Cause: text length.', '|')]
    [TestCase('Rows', 'HitRows|fixed size|rows of its pixels are cut|Cause: the control is lower than a line of its font.', '|')]
    [TestCase('Font', 'HitFont|fixed size|Font: Tahoma 14 bold|Cause: font size, with the font of its parent (Tahoma 8) the text fits.', '|')]
    [TestCase('Aligned', 'HitAligned|(TLabel, AutoSize, but Align = alTop sets its size)|has room for 56 px|Cause: text length.', '|')]
    procedure Messages(const pControl, pFirst, pSecond, pThird: string);
    /// <summary>The finding stands on the line that opens the object in the form file.</summary>
    [Test]
    procedure LineOfTheObject;
    /// <summary>Both rules are OFF and of the category visual.</summary>
    [Test]
    procedure OffAndVisual;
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
  AREA = 'v300formv6';
  FIXTURE = 'tests\lint-project\visualcut';
  RULE_TEXT = 'dfm-text-cut';
  RULE_CAPTION = 'dfm-caption-cut';
  BOTH = RULE_TEXT + ',' + RULE_CAPTION;
  APP = 'app';
  STYLED = 'styled';
  LIBRARY_NAME = 'lib';
  SHOWN = 200;

function TDLTV300VisualCutTest.LintAll(const pProject, pRules: string): string;
begin
  var Arguments: TArray<string>:= ['lint-all', '--quiet', '--db', TPath.Combine(FWork, pProject + '.sqlite'), '--json', '--config',
    TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules'), '--library-db', TPath.Combine(FWork, LIBRARY_NAME + '.sqlite')];
  if pRules <> '' then
    Arguments:= Arguments + ['--enable', pRules];
  Result:= TDLEngine.Run(Arguments, FWork).StdOut;
end;

procedure TDLTV300VisualCutTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  for var Project in [LIBRARY_NAME, APP, STYLED] do
    TDLEngine.Run(['index', TPath.Combine(FWork, 'src\' + Project), '--db', TPath.Combine(FWork, Project + '.sqlite')], FWork);
  FAll:= LintAll(APP, BOTH);
  FStyled:= LintAll(STYLED, BOTH);
end;

procedure TDLTV300VisualCutTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ `uText.HitWidth uText.HitLines`, sorted; a control that is reported twice stands there twice. }
class function TDLTV300VisualCutTest.Reported(const pJson, pRule: string): string;
begin
  var Doc:= TJSONObject.ParseJSONValue(pJson);
  var Names:= TList<string>.Create;
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson.Substring(0, SHOWN));
    for var Item in TJSONArray(Doc) do
      if Item.GetValue<string>('rule', '') = pRule then
        Names.Add(TPath.GetFileNameWithoutExtension(Item.GetValue<string>('file_path', '')) + '.' + Item.GetValue<string>('message', '').Split([' '])[0]);
    Names.Sort;
    Result:= string.Join(' ', Names.ToArray);
  finally
    Names.Free;
    Doc.Free;
  end;
end;

function TDLTV300VisualCutTest.MessageOf(const pRule, pControl: string): string;
begin
  Result:= '';
  var Doc:= TJSONObject.ParseJSONValue(FAll);
  try
    for var Item in TJSONArray(Doc) do
      if (Item.GetValue<string>('rule', '') = pRule) and Item.GetValue<string>('message', '').StartsWith(pControl + ' ') then
        Exit(Item.GetValue<string>('message', ''));
  finally
    Doc.Free;
  end;
end;

procedure TDLTV300VisualCutTest.TextCut;
begin
  // positive-control: dfm-text-cut
  Assert.AreEqual('uBase.HitInBase uHeir.HitInHeir uText.HitAligned uText.HitCx uText.HitCxCentre uText.HitCxLow uText.HitFont uText.HitLines uText.HitNamesake uText.HitRows ' +
    'uText.HitStatic uText.HitWidth uText.HitWord', Reported(FAll, RULE_TEXT));
end;

procedure TDLTV300VisualCutTest.CaptionCut;
begin
  // positive-control: dfm-caption-cut
  Assert.AreEqual('uCaption.HitButton uCaption.HitButtonLines uCaption.HitCheck uCaption.HitCxCheck uCaption.HitGroup uCaption.HitNamesake uCaption.HitRadio',
    Reported(FAll, RULE_CAPTION));
end;

procedure TDLTV300VisualCutTest.DefaultStyleController;
begin
  Assert.AreEqual('uStyled.HitOwnStyle', Reported(FStyled, RULE_TEXT));
end;

procedure TDLTV300VisualCutTest.Messages(const pControl, pFirst, pSecond, pThird: string);
begin
  var Text:= MessageOf(RULE_TEXT, pControl);
  Assert.Contains(Text, pFirst);
  Assert.Contains(Text, pSecond);
  Assert.Contains(Text, pThird);
end;

procedure TDLTV300VisualCutTest.LineOfTheObject;
begin
  var Lines:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\app\uText.dfm'));
  var Checked:= 0;
  var Doc:= TJSONObject.ParseJSONValue(FAll);
  try
    for var Item in TJSONArray(Doc) do
      if (Item.GetValue<string>('rule', '') = RULE_TEXT) and SameText(ExtractFileName(Item.GetValue<string>('file_path', '')), 'uText.dfm') then
      begin
        Assert.StartsWith('object ' + Item.GetValue<string>('message', '').Split([' '])[0] + ':', Lines[Item.GetValue<Integer>('start_line', 0) - 1].Trim);
        Inc(Checked);
      end;
  finally
    Doc.Free;
  end;
  Assert.IsTrue(Checked > 0, 'findings were compared');
end;

procedure TDLTV300VisualCutTest.OffAndVisual;
begin
  var Plain:= LintAll(APP, '');
  Assert.AreEqual('', Reported(Plain, RULE_TEXT) + Reported(Plain, RULE_CAPTION));
  var Doc:= TJSONObject.ParseJSONValue(TDLEngine.Run(['rules', '--json', '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut);
  try
    var Rows: TJSONArray:= if Doc is TJSONArray then TJSONArray(Doc) else (Doc as TJSONObject).GetValue<TJSONArray>('rules');
    var Found:= 0;
    for var Row in Rows do
      if (Row.GetValue<string>('id', '') = RULE_TEXT) or (Row.GetValue<string>('id', '') = RULE_CAPTION) then
      begin
        Inc(Found);
        Assert.AreEqual('visual', Row.GetValue<string>('category', ''));
      end;
    Assert.AreEqual(2, Found, 'rows of rules --json');
  finally
    Doc.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV300VisualCutTest);

end.
