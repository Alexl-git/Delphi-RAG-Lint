unit DLT.V311uirules.UiGuide;

/// <summary>The rules from public UI guidelines on tests\lint-project\uiguide.</summary>
/// <remarks>A control whose name starts with Hit takes part in a finding, one that starts with Ok must not; in a unit the comment at the end of
/// the line has that name. Every rule sees all forms, so a finding on the form of another rule makes its test red. Category v311uirules.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Findings, messages and defaults of the rules.</summary>
  [TestFixture]
  [Category('v311uirules')]
  TDLTV311UiGuideTest = class
  strict private
    FWork: string;
    FAll: string;
    function LintAll(const pRules: string): string;
    class function PlaceName(const pPath: string; pLine: Integer): string; static;
    class function Reported(const pJson, pRule: string): string; static;
    function MessageOf(const pRule: string): string;
  public
    /// <summary>Copies and indexes the projects once and runs lint-all with all the rules.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>Each rule reports the places that are wrong and no other: `unit.name`, sorted.</summary>
    /// <remarks>Silent, by rule. dfm-dialog-no-escape: Cancel = True, also set in code; code that looks at the key; a form that is not modal.
    /// dfm-dialog-no-default: a dialog without a field. dfm-default-twice: a hidden button. dfm-button-order: no OK in the row.
    /// dfm-button-heights: a button far away. dfm-icon-button-no-hint: a hint of its own, of the action or from code. dfm-input-no-label:
    /// a label beside or above, a second field in the row, TextHint, a read-only field, the only field of a group; a label whose size is not in the form file, and
    /// a field beside a label whose place cannot be told. dfm-access-key-missing: a form where most controls have no key. dfm-shortcut-ctrl-alt: Ctrl+Shift. dfm-radio-none-selected: a choice from code.
    /// dfm-target-too-small: a long narrow button. dfm-tabstop-off: an Alt key, Enter, a read-only field, code. msg-*: a text whose end is not
    /// known, a text that names the button, MB_DEFBUTTON2, a report of an error. devexpress-with-vcl-style: a program without DevExpress controls,
    /// the style Windows.</remarks>
    [Test]
    [TestCase('Escape', 'dfm-dialog-no-escape|uEscAsked.HitAsked uEscHidden.HitHidden uEscKind.HitKind uEscNone.HitCancel', '|')]
    [TestCase('NoDefault', 'dfm-dialog-no-default|uEnterNone.HitOk', '|')]
    [TestCase('TwoDefaults', 'dfm-default-twice|uEnterTwice.HitSecond', '|')]
    [TestCase('DestructiveDefault', 'dfm-destructive-default|uErase.HitDelete', '|')]
    [TestCase('Order', 'dfm-button-order|uRows.HitLeft', '|')]
    [TestCase('Heights', 'dfm-button-heights|uRows.HitHigh', '|')]
    [TestCase('Icon', 'dfm-icon-button-no-hint|uIcons.HitIcon', '|')]
    [TestCase('Input', 'dfm-input-no-label|uInputs.HitAlone uInputsCx.HitBare uInputsCx.HitEmpty uInputsCx.HitFar', '|')]
    [TestCase('AccessKey', 'dfm-access-key-missing|uKeys.HitPrint', '|')]
    [TestCase('CtrlAlt', 'dfm-shortcut-ctrl-alt|uMenus.HitAltGr', '|')]
    [TestCase('Submenu', 'dfm-submenu-ellipsis|uMenus.HitMore', '|')]
    [TestCase('Choice', 'dfm-radio-none-selected|uChoice.HitGroup uChoice.HitUp', '|')]
    [TestCase('Target', 'dfm-target-too-small|uSmall.HitTiny', '|')]
    [TestCase('Font', 'dfm-font-too-small|uSmall.HitFont', '|')]
    [TestCase('TabStop', 'dfm-tabstop-off|uTabStops.HitMouse', '|')]
    [TestCase('Style', 'devexpress-with-vcl-style|SkinApp.HitStyle', '|')]
    [TestCase('QuestionButtons', 'msg-question-buttons|uMessages.HitNoNo uMessages.HitStatement', '|')]
    [TestCase('OkCancel', 'msg-ok-cancel-question|uMessages.HitOkCancel', '|')]
    [TestCase('DestructiveAnswer', 'msg-destructive-default|uMessages.HitDelete uMessages.HitWindows', '|')]
    procedure Finds(const pRule, pExpected: string);
    /// <summary>The message names the control and what is wrong with it.</summary>
    [Test]
    [TestCase('Escape', 'dfm-dialog-no-escape|EscHidden|HitHidden ("Cancel")', '|')]
    [TestCase('Order', 'dfm-button-order|HitLeft ("Cancel")|OkRight ("OK")', '|')]
    [TestCase('Heights', 'dfm-button-heights|33|25', '|')]
    [TestCase('AccessKey', 'dfm-access-key-missing|HitPrint ("Print", P is free)|4 controls', '|')]
    [TestCase('CtrlAlt', 'dfm-shortcut-ctrl-alt|HitAltGr|Ctrl+Alt+E', '|')]
    [TestCase('Target', 'dfm-target-too-small|HitTiny|12 x 12', '|')]
    [TestCase('Style', 'devexpress-with-vcl-style|TrySetStyle|SkinButton (TcxButton) on Skinned', '|')]
    procedure Messages(const pRule, pFirst, pSecond: string);
    /// <summary>The rules are of the category visual; without a setting only those that are on report something.</summary>
    [Test]
    procedure DefaultsAndCategory;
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
  AREA = 'v311uirules';
  FIXTURE = 'tests\lint-project\uiguide';
  // positive-control: dfm-dialog-no-escape
  // positive-control: dfm-dialog-no-default
  // positive-control: dfm-default-twice
  // positive-control: dfm-destructive-default
  // positive-control: dfm-button-order
  // positive-control: dfm-button-heights
  // positive-control: dfm-icon-button-no-hint
  // positive-control: dfm-input-no-label
  // positive-control: dfm-access-key-missing
  // positive-control: dfm-shortcut-ctrl-alt
  // positive-control: dfm-submenu-ellipsis
  // positive-control: dfm-radio-none-selected
  // positive-control: dfm-target-too-small
  // positive-control: dfm-font-too-small
  // positive-control: dfm-tabstop-off
  // positive-control: devexpress-with-vcl-style
  // positive-control: msg-question-buttons
  // positive-control: msg-ok-cancel-question
  // positive-control: msg-destructive-default
  RULES_ON: array[0..5] of string = ('dfm-dialog-no-escape', 'dfm-dialog-no-default', 'dfm-icon-button-no-hint', 'dfm-access-key-missing',
    'msg-ok-cancel-question', 'msg-destructive-default');
  RULES_OFF: array[0..12] of string = ('dfm-default-twice', 'dfm-destructive-default', 'dfm-button-order', 'dfm-button-heights', 'dfm-input-no-label',
    'dfm-shortcut-ctrl-alt', 'dfm-submenu-ellipsis', 'dfm-radio-none-selected', 'dfm-target-too-small', 'dfm-font-too-small', 'dfm-tabstop-off',
    'devexpress-with-vcl-style', 'msg-question-buttons');
  APP = 'app';
  LIBRARY_NAME = 'lib';
  SHOWN = 200;

function TDLTV311UiGuideTest.LintAll(const pRules: string): string;
begin
  var Arguments: TArray<string>:= ['lint-all', '--quiet', '--db', TPath.Combine(FWork, APP + '.sqlite'), '--json', '--config',
    TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules'), '--library-db', TPath.Combine(FWork, LIBRARY_NAME + '.sqlite')];
  if pRules <> '' then
    Arguments:= Arguments + ['--enable', pRules];
  Result:= TDLEngine.Run(Arguments, FWork).StdOut;
end;

procedure TDLTV311UiGuideTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  for var Project in [LIBRARY_NAME, APP] do
    TDLEngine.Run(['index', TPath.Combine(FWork, 'src\' + Project), '--db', TPath.Combine(FWork, Project + '.sqlite')], FWork);
  FAll:= LintAll(string.Join(',', RULES_ON) + ',' + string.Join(',', RULES_OFF));
end;

procedure TDLTV311UiGuideTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ `object HitOk: TButton` gives HitOk, `MessageDlg(..); // HitDelete` gives HitDelete. }
class function TDLTV311UiGuideTest.PlaceName(const pPath: string; pLine: Integer): string;
begin
  var Lines:= TFile.ReadAllLines(pPath);
  Assert.IsTrue((pLine > 0) and (pLine <= Length(Lines)), Format('line %d of %s', [pLine, pPath]));
  var Text:= Lines[pLine - 1].Trim;
  Result:= if SameText(TPath.GetExtension(pPath), '.dfm') then Text.Split([' ', ':'])[1] else Text.Substring(Text.LastIndexOf('// ') + 3);
end;

class function TDLTV311UiGuideTest.Reported(const pJson, pRule: string): string;
begin
  var Doc:= TJSONObject.ParseJSONValue(pJson);
  var Names:= TList<string>.Create;
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson.Substring(0, SHOWN));
    for var Item in TJSONArray(Doc) do
      if Item.GetValue<string>('rule', '') = pRule then
      begin
        var Path:= Item.GetValue<string>('file_path', '');
        Names.Add(TPath.GetFileNameWithoutExtension(Path) + '.' + PlaceName(Path, Item.GetValue<Integer>('start_line', 0)));
      end;
    Names.Sort;
    Result:= string.Join(' ', Names.ToArray);
  finally
    Names.Free;
    Doc.Free;
  end;
end;

function TDLTV311UiGuideTest.MessageOf(const pRule: string): string;
begin
  Result:= '';
  var Doc:= TJSONObject.ParseJSONValue(FAll);
  try
    for var Item in TJSONArray(Doc) do
      if Item.GetValue<string>('rule', '') = pRule then
        Result:= Result + Item.GetValue<string>('message', '') + sLineBreak;
  finally
    Doc.Free;
  end;
end;

procedure TDLTV311UiGuideTest.Finds(const pRule, pExpected: string);
begin
  Assert.AreEqual(pExpected, Reported(FAll, pRule));
end;

procedure TDLTV311UiGuideTest.Messages(const pRule, pFirst, pSecond: string);
begin
  var Text:= MessageOf(pRule);
  Assert.Contains(Text, pFirst);
  Assert.Contains(Text, pSecond);
end;

procedure TDLTV311UiGuideTest.DefaultsAndCategory;
begin
  var Plain:= LintAll('');
  for var Rule in RULES_ON do
    Assert.AreEqual(Reported(FAll, Rule), Reported(Plain, Rule), Rule);
  for var Rule in RULES_OFF do
    Assert.AreEqual('', Reported(Plain, Rule), Rule);
  var Doc:= TJSONObject.ParseJSONValue(TDLEngine.Run(['rules', '--json', '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut);
  try
    var Rows: TJSONArray:= if Doc is TJSONArray then TJSONArray(Doc) else (Doc as TJSONObject).GetValue<TJSONArray>('rules');
    var Found:= 0;
    for var Row in Rows do
      if TArray.Contains<string>(RULES_ON, Row.GetValue<string>('id', '')) or TArray.Contains<string>(RULES_OFF, Row.GetValue<string>('id', '')) then
      begin
        Inc(Found);
        Assert.AreEqual('visual', Row.GetValue<string>('category', ''));
      end;
    Assert.AreEqual(Integer(Length(RULES_ON) + Length(RULES_OFF)), Found, 'rows of rules --json');
  finally
    Doc.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311UiGuideTest);

end.
