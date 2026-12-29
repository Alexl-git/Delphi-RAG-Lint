unit DLT.V300formv7.Overlap;

/// <summary>dfm-label-overlap, dfm-control-overlap and dfm-controls-same-place on the project tests\lint-project\visualoverlap.</summary>
/// <remarks>A control whose name starts with Hit must be reported, one that starts with Ok must not. OverlapForm is the form of the rule before
/// 2.10. Category v300formv7.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Findings and messages of the three rules.</summary>
  [TestFixture]
  [Category('v300formv7')]
  TDLTV300VisualOverlapTest = class
  strict private
    FWork: string;
    FAll: string;
    function LintAll(const pRules: string): string;
    class function Reported(const pJson, pRule: string): string; static;
    function MessageOf(const pRule, pControl: string): string;
  public
    /// <summary>Copies and indexes the project once and runs lint-all with the three rules.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>dfm-label-overlap reports a text under an edit and across another text. Silent: a text the label cuts before the other
    /// control, the empty part of a fixed label, the empty rows below the letters, a hidden control, one that code shows or moves, a place
    /// holder, a bevel, a control on another page, a label wholly under the other control.</summary>
    [Test]
    procedure LabelOverlap;
    /// <summary>dfm-control-overlap reports strips of 3 to 12 pixels; one that an heir makes is reported in the heir, one of the ancestor only
    /// there, also when the heir gives one of the two another size. Silent: two pixels, a deep overlap, a control that also has a deep one, the
    /// empty part of a check box.</summary>
    [Test]
    procedure ControlOverlap;
    /// <summary>dfm-controls-same-place reports the lower control, once. Silent: a control on a panel or in a bevel, a pair that code shows in
    /// turn, two that Align lays over each other.</summary>
    [Test]
    procedure SamePlace;
    /// <summary>The message says fixed size or AutoSize, how much is shared, and the cause.</summary>
    [Test]
    [TestCase('Length', 'dfm-label-overlap|HitLength (TLabel, AutoSize)|under EditLength (TEdit, AutoSize). Cause: text-length.', '|')]
    [TestCase('Font', 'dfm-label-overlap|HitFont (TLabel, AutoSize)|under EditFont (TEdit, AutoSize). Cause: font-size.', '|')]
    [TestCase('Place', 'dfm-label-overlap|HitPlace (TLabel, AutoSize)|Cause: placement.', '|')]
    [TestCase('Fixed', 'dfm-label-overlap|HitFixed (TLabel, fixed size)|Cause: text-length.', '|')]
    [TestCase('Texts', 'dfm-label-overlap|HitOnText (TLabel, AutoSize)|across the text of OtherText (TLabel, AutoSize). Cause: text-length.', '|')]
    [TestCase('Strip', 'dfm-control-overlap|HitStrip (TEdit, AutoSize)|a strip of 100 x 5 px of Upper (TButton, fixed size). Cause: placement.', '|')]
    [TestCase('StripFont', 'dfm-control-overlap|HitUnderTall (TEdit, AutoSize)|Tall (TEdit, AutoSize). Cause: font-size.', '|')]
    [TestCase('StripText', 'dfm-control-overlap|HitByText (TEdit, AutoSize)|Check (TCheckBox, fixed size). Cause: text-length.', '|')]
    [TestCase('Hidden', 'dfm-controls-same-place|HitHidden (TButton, fixed size)|lies wholly under Cover (TPanel, fixed size), and no code', '|')]
    [TestCase('Inside', 'dfm-controls-same-place|HitHasInside (TMemo, fixed size)|has in its place Inside (TButton, fixed size)', '|')]
    procedure Messages(const pRule, pStart, pPart: string);
    /// <summary>A finding stands on the line that opens the object in the form file.</summary>
    [Test]
    procedure LineOfTheObject;
    /// <summary>dfm-label-overlap is ON since 2.12, the two others are OFF; all three are of the category visual.</summary>
    [Test]
    procedure DefaultsAndVisual;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA = 'v300formv7';
  FIXTURE = 'tests\lint-project\visualoverlap';
  RULE_LABEL = 'dfm-label-overlap';
  RULE_CONTROL = 'dfm-control-overlap';
  RULE_PLACE = 'dfm-controls-same-place';
  ALL_RULES: array[0..2] of string = (RULE_LABEL, RULE_CONTROL, RULE_PLACE);
  APP = 'app';
  LIBRARY_NAME = 'lib';
  SHOWN = 200;

function TDLTV300VisualOverlapTest.LintAll(const pRules: string): string;
begin
  var Arguments: TArray<string>:= ['lint-all', '--quiet', '--db', TPath.Combine(FWork, APP + '.sqlite'), '--json', '--config',
    TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules'), '--library-db', TPath.Combine(FWork, LIBRARY_NAME + '.sqlite')];
  if pRules <> '' then
    Arguments:= Arguments + ['--enable', pRules];
  Result:= TDLEngine.Run(Arguments, FWork).StdOut;
end;

procedure TDLTV300VisualOverlapTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  for var Project in [LIBRARY_NAME, APP] do
    TDLEngine.Run(['index', TPath.Combine(FWork, 'src\' + Project), '--db', TPath.Combine(FWork, Project + '.sqlite')], FWork);
  FAll:= LintAll(string.Join(',', ALL_RULES));
end;

procedure TDLTV300VisualOverlapTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ `uBoxForm.HitStrip`, sorted; a control that is reported twice stands there twice. }
class function TDLTV300VisualOverlapTest.Reported(const pJson, pRule: string): string;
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

function TDLTV300VisualOverlapTest.MessageOf(const pRule, pControl: string): string;
begin
  Result:= '';
  var Doc:= TJSONObject.ParseJSONValue(FAll);
  try
    for var Item in TJSONArray(Doc) do
      if (Item.GetValue<string>('rule', '') = pRule) and Item.GetValue<string>('message', '').StartsWith(pControl) then
        Exit(Item.GetValue<string>('message', ''));
  finally
    Doc.Free;
  end;
end;

procedure TDLTV300VisualOverlapTest.LabelOverlap;
begin
  // positive-control: dfm-label-overlap
  Assert.AreEqual('uLabelForm.HitFixed uLabelForm.HitFont uLabelForm.HitLength uLabelForm.HitOnBevel uLabelForm.HitOnText uLabelForm.HitPlace', Reported(FAll, RULE_LABEL));
end;

procedure TDLTV300VisualOverlapTest.ControlOverlap;
begin
  // positive-control: dfm-control-overlap
  Assert.AreEqual('uBaseForm.HitInBase uBoxForm.HitByText uBoxForm.HitStrip uBoxForm.HitUnderTall uHeirForm.HitInHeir',
    Reported(FAll, RULE_CONTROL));
end;

procedure TDLTV300VisualOverlapTest.SamePlace;
begin
  // positive-control: dfm-controls-same-place
  Assert.AreEqual('OverlapForm.AlG OverlapForm.BtnA OverlapForm.LstM uBoxForm.HitHasInside uBoxForm.HitHidden uBoxForm.HitSame uBoxForm.HitTextGone uBoxForm.HitTwice uLabelForm.OkWhollyUnder',
    Reported(FAll, RULE_PLACE));
end;

procedure TDLTV300VisualOverlapTest.Messages(const pRule, pStart, pPart: string);
begin
  Assert.Contains(MessageOf(pRule, pStart), pPart);
end;

procedure TDLTV300VisualOverlapTest.LineOfTheObject;
begin
  var Checked:= 0;
  var Doc:= TJSONObject.ParseJSONValue(FAll);
  try
    for var Item in TJSONArray(Doc) do
      if MatchText(Item.GetValue<string>('rule', ''), ALL_RULES) then
      begin
        var Lines:= TFile.ReadAllLines(Item.GetValue<string>('file_path', ''));
        Assert.Contains(Lines[Item.GetValue<Integer>('start_line', 0) - 1], ' ' + Item.GetValue<string>('message', '').Split([' '])[0] + ':');
        Inc(Checked);
      end;
  finally
    Doc.Free;
  end;
  Assert.IsTrue(Checked > 0, 'findings were compared');
end;

procedure TDLTV300VisualOverlapTest.DefaultsAndVisual;
begin
  var Plain:= LintAll('');
  for var Rule in ALL_RULES do
    Assert.AreEqual(Rule = RULE_LABEL, Reported(Plain, Rule) <> '', Rule);
  var Doc:= TJSONObject.ParseJSONValue(TDLEngine.Run(['rules', '--json', '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut);
  try
    var Rows: TJSONArray:= if Doc is TJSONArray then TJSONArray(Doc) else (Doc as TJSONObject).GetValue<TJSONArray>('rules');
    var Found:= 0;
    for var Row in Rows do
      if MatchText(Row.GetValue<string>('id', ''), ALL_RULES) then
      begin
        Inc(Found);
        Assert.AreEqual('visual', Row.GetValue<string>('category', ''));
      end;
    Assert.AreEqual(Length(ALL_RULES), Found, 'rows of rules --json');
  finally
    Doc.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV300VisualOverlapTest);

end.
