unit DLT.V311uirulesb.UiGuideB;

/// <summary>The rules from public UI guidelines on tests\lint-project\uiguideb, second half.</summary>
/// <remarks>A control whose name starts with Hit takes part in a finding, one that starts with Ok must not; in a unit the comment at the end of
/// the line has that name. Every rule sees all forms, so a finding on the form of another rule makes its test red. Category v311uirulesb.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Findings, messages and defaults of the rules.</summary>
  [TestFixture]
  [Category('v311uirulesb')]
  TDLTV311UiGuideBTest = class
  strict private
    FWork: string;
    FAll: string;
    function LintAll(const pRules: string; const pProject: string = 'app'): string;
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
    /// <remarks>Silent, by rule. dfm-ellipsis-dots: three dots. dfm-command-no-ellipsis: three dots; a handler that asks only sometimes or not at
    /// all. dfm-shortcut-alt-letter: the letter is free, or its owner does the same. dfm-shortcut-known-key: Ctrl+C on Copy; a key given twice (dfm-conflicting-shortcut). dfm-hint-too-long:
    /// 25 words; a long part for the status bar; ShowHint = False (dfm-hint-inactive). dfm-radio-count: seven options; a list that code changes; two radio buttons. dfm-dialog-position:
    /// Position set in the form, in an ancestor, in its code or by the caller; a routine that gets the form; a form that is not modal, or that only opens one; the form of
    /// another program with the same class name. dfm-window-too-big: a border that can be
    /// moved, scroll bars, a form designed at 192 dpi. dfm-tabs-single: two tabs, a page added in code. msg-*: a plain sentence, abbreviations, a
    /// text that is not known, icons that fit. A control of a frame is reported once, in the frame.</remarks>
    [Test]
    [TestCase('Dots', 'dfm-ellipsis-dots|uCommands.HitFont uStrip.HitColour', '|')]
    [TestCase('NoEllipsis', 'dfm-command-no-ellipsis|uCommands.HitOpen', '|')]
    [TestCase('AltLetter', 'dfm-shortcut-alt-letter|uCommands.HitFilter', '|')]
    [TestCase('KnownKey', 'dfm-shortcut-known-key|uCommands.HitCloseAll', '|')]
    [TestCase('Hint', 'dfm-hint-too-long|uCommands.HitWordy', '|')]
    [TestCase('Radios', 'dfm-radio-count|uRadios.HitEight uRadios.HitOnly', '|')]
    [TestCase('Position', 'dfm-dialog-position|uHitAsked.HitAsked uHitPlace.HitPlace uHitWith.HitWith', '|')]
    [TestCase('TooBig', 'dfm-window-too-big|uHitWide.HitWide', '|')]
    [TestCase('SingleTab', 'dfm-tabs-single|uTabs.HitPages', '|')]
    [TestCase('Wording', 'msg-wording|uWords.HitCapitals uWords.HitIllegal uWords.HitMarks', '|')]
    [TestCase('Icon', 'msg-icon|uWords.HitFailure uWords.HitNoQuestion uWords.HitSuccess uWords.HitWindows', '|')]
    procedure Finds(const pRule, pExpected: string);
    /// <summary>The message names the control and what is wrong with it.</summary>
    [Test]
    [TestCase('NoEllipsis', 'dfm-command-no-ellipsis|OpenDialog|"Open..."', '|')]
    [TestCase('AltLetter', 'dfm-shortcut-alt-letter|Alt+F|FileMenu ("File")', '|')]
    [TestCase('KnownKey', 'dfm-shortcut-known-key|Ctrl+O|Open', '|')]
    [TestCase('Hint', 'dfm-hint-too-long|HitWordy|26 words', '|')]
    [TestCase('Position', 'dfm-dialog-position|300, 200|poOwnerFormCenter', '|')]
    [TestCase('Icon', 'msg-icon|with the icon for information|with the icon for an error', '|')]
    procedure Messages(const pRule, pFirst, pSecond: string);
    /// <summary>A program that sets how long hints stay has no finding for a long hint; its other findings are there.</summary>
    [Test]
    procedure HintsThatStay;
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
  AREA = 'v311uirulesb';
  FIXTURE = 'tests\lint-project\uiguideb';
  { the library classes that both halves of the rules need }
  SHARED_LIBRARY = 'tests\lint-project\uiguide\lib';
  // positive-control: dfm-ellipsis-dots
  // positive-control: dfm-command-no-ellipsis
  // positive-control: dfm-shortcut-alt-letter
  // positive-control: dfm-shortcut-known-key
  // positive-control: dfm-hint-too-long
  // positive-control: dfm-radio-count
  // positive-control: dfm-dialog-position
  // positive-control: dfm-window-too-big
  // positive-control: dfm-tabs-single
  // positive-control: msg-wording
  // positive-control: msg-icon
  RULES_ON: array[0..0] of string = ('dfm-dialog-position');
  RULES_OFF: array[0..9] of string = ('dfm-ellipsis-dots', 'dfm-command-no-ellipsis', 'dfm-shortcut-alt-letter', 'dfm-shortcut-known-key',
    'dfm-hint-too-long', 'dfm-radio-count', 'dfm-window-too-big', 'dfm-tabs-single', 'msg-wording', 'msg-icon');
  STAY = 'stay';
  APP = 'app';
  LIBRARY_NAME = 'lib';
  SHOWN = 200;

function TDLTV311UiGuideBTest.LintAll(const pRules: string; const pProject: string): string;
begin
  var Arguments: TArray<string>:= ['lint-all', '--quiet', '--db', TPath.Combine(FWork, pProject + '.sqlite'), '--json', '--config',
    TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules'), '--library-db', TPath.Combine(FWork, LIBRARY_NAME + '.sqlite')];
  if pRules <> '' then
    Arguments:= Arguments + ['--enable', pRules];
  Result:= TDLEngine.Run(Arguments, FWork).StdOut;
end;

procedure TDLTV311UiGuideBTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  for var Shared in TDirectory.GetFiles(TDLPaths.Repo(SHARED_LIBRARY)) do
    TFile.Copy(Shared, TPath.Combine(FWork, 'src\' + LIBRARY_NAME + '\' + TPath.GetFileName(Shared)));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  for var Project in [LIBRARY_NAME, APP, STAY] do
    TDLEngine.Run(['index', TPath.Combine(FWork, 'src\' + Project), '--db', TPath.Combine(FWork, Project + '.sqlite')], FWork);
  FAll:= LintAll(string.Join(',', RULES_ON) + ',' + string.Join(',', RULES_OFF));
end;

procedure TDLTV311UiGuideBTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ `object HitOk: TButton` gives HitOk, `MessageDlg(..); // HitDelete` gives HitDelete. }
class function TDLTV311UiGuideBTest.PlaceName(const pPath: string; pLine: Integer): string;
begin
  var Lines:= TFile.ReadAllLines(pPath);
  Assert.IsTrue((pLine > 0) and (pLine <= Length(Lines)), Format('line %d of %s', [pLine, pPath]));
  var Text:= Lines[pLine - 1].Trim;
  Result:= if SameText(TPath.GetExtension(pPath), '.dfm') then Text.Split([' ', ':'])[1] else Text.Substring(Text.LastIndexOf('// ') + 3);
end;

class function TDLTV311UiGuideBTest.Reported(const pJson, pRule: string): string;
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

function TDLTV311UiGuideBTest.MessageOf(const pRule: string): string;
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

procedure TDLTV311UiGuideBTest.Finds(const pRule, pExpected: string);
begin
  Assert.AreEqual(pExpected, Reported(FAll, pRule));
end;

procedure TDLTV311UiGuideBTest.Messages(const pRule, pFirst, pSecond: string);
begin
  var Text:= MessageOf(pRule);
  Assert.Contains(Text, pFirst);
  Assert.Contains(Text, pSecond);
end;

procedure TDLTV311UiGuideBTest.HintsThatStay;
begin
  var Json:= LintAll('dfm-hint-too-long,dfm-ellipsis-dots', STAY);
  Assert.AreEqual('uStay.OkStays', Reported(Json, 'dfm-ellipsis-dots'));
  Assert.AreEqual('', Reported(Json, 'dfm-hint-too-long'));
end;

procedure TDLTV311UiGuideBTest.DefaultsAndCategory;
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
  TDUnitX.RegisterTestFixture(TDLTV311UiGuideBTest);

end.