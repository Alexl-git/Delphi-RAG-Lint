unit DLT.V311uifaults.Rules;

/// <summary>The rules of DRagLint.V311.FaultRules on tests\lint-project\uifaults: with an index of the platform library, without one, and as a
/// Delphi 5 project, which has only a .dpr and binary form files.</summary>
/// <remarks>In a form file a control whose name starts with Hit takes part in a finding, one that starts with Ok must not. In a unit the line
/// of a finding ends in a comment `hit rule`. Category v311uifaults.</remarks>

// positive-control: dfm-button-wrong-result
// positive-control: dfm-control-never-on
// positive-control: dfm-default-caption
// positive-control: dfm-command-text-twice
// positive-control: dfm-resize-leaves-empty
// positive-control: dfm-form-off-screen
// positive-control: dfm-form-not-scaled
// positive-control: input-text-not-checked
// positive-control: item-index-not-checked
// positive-control: ampersand-in-caption
// positive-control: date-order-fixed-on-screen
// positive-control: message-box-in-loop
// positive-control: modal-form-not-freed
// positive-control: modal-result-ignored
// positive-control: command-does-nothing

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Findings of the rules for faults of the user interface.</summary>
  [TestFixture]
  [Category('v311uifaults')]
  TDLTV311UiFaultsTest = class
  strict private
    FWork: string;
    FWithLibrary: string;
    FWithout: string;
    FOld: string;
    function LintAll(const pProject: string; const pEnable, pLibrary: Boolean): string;
    procedure MakeOldProject;
    class function Forms(const pJson, pRule: string): string; static;
    class function Lines(const pJson, pRule: string): string; static;
    function Marked(const pRule: string): string;
  public
    /// <summary>Copies and indexes the projects once and runs lint-all with the rules on, with and without a library.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>The findings in form files are exactly the expected ones, and the same for a Delphi 5 project.</summary>
    [Test]
    [TestCase('WrongResult', 'dfm-button-wrong-result|uResult.HitCancel uResult.HitKind', '|')]
    [TestCase('NeverOn', 'dfm-control-never-on|uNever.HitHidden uNever.HitItem uNever.HitList uNever.HitOff', '|')]
    [TestCase('DefaultCaption', 'dfm-default-caption|uDead.Memo1 uTexts.Button1 uTexts.CheckBox1 uTexts.Edit1 uTexts.Form7 uTexts.Label1 uTexts.Memo1 uTexts.Panel1', '|')]
    [TestCase('TextTwice', 'dfm-command-text-twice|uTwice.HitSave uTwice.HitSecond', '|')]
    [TestCase('ResizeEmpty', 'dfm-resize-leaves-empty|uResize.HitGrid', '|')]
    [TestCase('OffScreen', 'dfm-form-off-screen|uPlace.HitPlace uPlaceTop.HitTop', '|')]
    [TestCase('NotScaled', 'dfm-form-not-scaled|uScale.HitScale', '|')]
    procedure FormFindings(const pRule, pExpected: string);
    /// <summary>The findings in units are exactly the marked lines, with and without an index of the platform library.</summary>
    [Test]
    [TestCase('InputRaw', 'input-text-not-checked')]
    [TestCase('IndexRaw', 'item-index-not-checked')]
    [TestCase('Ampersand', 'ampersand-in-caption')]
    [TestCase('DateOrder', 'date-order-fixed-on-screen')]
    [TestCase('MessageLoop', 'message-box-in-loop')]
    [TestCase('ModalKept', 'modal-form-not-freed')]
    [TestCase('ResultIgnored', 'modal-result-ignored')]
    [TestCase('DeadCommand', 'command-does-nothing')]
    [TestCase('DeadControl', 'unconnected-control')]
    [TestCase('LocaleLeavesInput', 'locale-sensitive-conversion')]
    procedure CodeFindings(const pRule: string);
    /// <summary>input-text-not-checked reports the first conversion of a routine and names the other controls in its text.</summary>
    [Test]
    procedure InputNamesTheOthers;
    /// <summary>Without a setting only the rules that are ON report, and each has a row in rules --json.</summary>
    [Test]
    procedure Defaults;
  end;

  /// <summary>A review mark that names unconnected-control on a button or a menu item is valid for command-does-nothing, the rule that reports
  /// these since 2.11. One place has one finding of the two form place rules.</summary>
  [TestFixture]
  [Category('v311uifaults')]
  TDLTV311OldMarkTest = class
  strict private
    FWork: string;
    function Counts(const pButton, pEdit, pClick, pConfig: string; const pWholeProject: Boolean): string;
    class function MarkOf(const pField, pRule: string): string; static;
  public
    /// <summary>Work folder.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Findings of command-does-nothing, unconnected-control, review-marker-stale and review-marker-unused, with a mark on the
    /// field of the button; `lint` of the unit and `lint-all` agree.</summary>
    /// <param name="pMark">The rule the mark names; empty = no mark.</param>
    /// <param name="pExpected">The four numbers.</param>
    [Test]
    [TestCase('None', '|1 1 0 0', '|')]
    [TestCase('OldName', 'unconnected-control|0 1 0 0', '|')]
    [TestCase('NewName', 'command-does-nothing|0 1 0 0', '|')]
    [TestCase('OtherRule', 'hanging-handler|1 1 0 1', '|')]
    procedure ButtonMark(const pMark, pExpected: string);
    /// <summary>The old name is no free pass: a wrong hash is stale, a mark on a working button is unused, the mark with the new name decides
    /// when both are there, and the new name does not cover an input control.</summary>
    [Test]
    procedure OldNameIsStillChecked;
    /// <summary>With command-does-nothing off in the settings the old mark is not called unused.</summary>
    [Test]
    procedure RuleOff_MarkIsKept;
    /// <summary>The editor asks MarkSuppresses: the same answer, for `dl:ok` and for `drag-lint:ignore`.</summary>
    [Test]
    procedure EditorAgrees;
    /// <summary>A dialog saved outside the screen has one finding, the one of dfm-dialog-position; dfm-form-off-screen keeps a form the other
    /// rule does not report, and every form when the other rule does not run.</summary>
    [Test]
    procedure OnePlaceOneFinding;
    /// <summary>input-text-not-checked and unchecked-conversion on one conversion: with both on only the first reports it, also when a second
    /// conversion stands on the line; the first one has one finding for a routine, so the older rule keeps the further conversions; with the
    /// first one off the older rule reports everything. A mark with the older name holds in both
    /// settings.</summary>
    /// <param name="pConfig">The settings.</param>
    /// <param name="pMarked">Is the first conversion marked with the older name?</param>
    /// <param name="pExpected">Findings of the new rule, of the older one, stale marks, unused marks.</param>
    [Test]
    [TestCase('BothOn', '{"enabled": ["unchecked-conversion", "input-text-not-checked"]}|False|1 3 0 0', '|')]
    [TestCase('NewOff', '{"enabled": ["unchecked-conversion"], "disabled": ["input-text-not-checked"]}|False|0 4 0 0', '|')]
    [TestCase('NewOnly', '{"enabled": ["input-text-not-checked"]}|False|1 0 0 0', '|')]
    [TestCase('OnlyOldOn', '{"enabled": ["unchecked-conversion"]}|False|0 4 0 0', '|')]
    [TestCase('Default', '{}|False|0 0 0 0', '|')]
    [TestCase('BothOnMarked', '{"enabled": ["unchecked-conversion", "input-text-not-checked"]}|True|0 3 0 0', '|')]
    [TestCase('NewOffMarked', '{"enabled": ["unchecked-conversion"], "disabled": ["input-text-not-checked"]}|True|0 3 0 0', '|')]
    procedure ConversionOnce(const pConfig: string; const pMarked: Boolean; const pExpected: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.Lint.MarkerHash,
  DRagLint.Lint.ReviewMarker,
  DRagLint.Lint.Supersede,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA = 'v311uifaults';
  FIXTURE = 'tests\lint-project\uifaults';
  APP = 'app';
  OLD = 'old';
  LIBRARY_NAME = 'lib';
  SHOWN = 200;
  MARK = '// hit ';
  NEW_RULES: array[0..14] of string = ('dfm-button-wrong-result', 'dfm-control-never-on', 'dfm-default-caption', 'dfm-command-text-twice',
    'dfm-resize-leaves-empty', 'dfm-form-off-screen', 'dfm-form-not-scaled', 'input-text-not-checked', 'item-index-not-checked', 'ampersand-in-caption',
    'date-order-fixed-on-screen', 'message-box-in-loop', 'modal-form-not-freed', 'modal-result-ignored', 'command-does-nothing');
  NEIGHBOURS = ',unconnected-control,locale-sensitive-conversion';
  ON_RULES: TArray<string> = ['dfm-default-caption', 'dfm-control-never-on', 'date-order-fixed-on-screen', 'dfm-resize-leaves-empty', 'message-box-in-loop', 'command-does-nothing'];

function TDLTV311UiFaultsTest.LintAll(const pProject: string; const pEnable, pLibrary: Boolean): string;
begin
  var Arguments: TArray<string>:= ['lint-all', '--quiet', '--db', TPath.Combine(FWork, pProject + '.sqlite'), '--json', '--config',
    TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')];
  if pLibrary then
    Arguments:= Arguments + ['--library-db', TPath.Combine(FWork, LIBRARY_NAME + '.sqlite')];
  if pEnable then
    Arguments:= Arguments + ['--enable', string.Join(',', NEW_RULES) + NEIGHBOURS];
  Result:= TDLEngine.Run(Arguments, FWork).StdOut;
end;

{ The same sources as Delphi 5 leaves them: binary form files, a .dpr and no .dproj. }
procedure TDLTV311UiFaultsTest.MakeOldProject;
begin
  var Folder:= TPath.Combine(FWork, 'src\' + OLD);
  TDirectory.Copy(TPath.Combine(FWork, 'src\' + APP), Folder);
  for var Path in TDirectory.GetFiles(Folder, '*.dfm') do
  begin
    var Text:= TStringStream.Create(TFile.ReadAllText(Path));
    var Binary:= TMemoryStream.Create;
    try
      ObjectTextToResource(Text, Binary);
      Binary.SaveToFile(Path);
    finally
      Binary.Free;
      Text.Free;
    end;
  end;
  var Members: TArray<string>:= nil;
  for var Path in TDirectory.GetFiles(Folder, '*.pas') do
    Members:= Members + [Format('  %s in ''%s''', [TPath.GetFileNameWithoutExtension(Path), TPath.GetFileName(Path)])];
  var Program_:= TPath.Combine(Folder, 'Old.dpr');
  TFile.WriteAllText(Program_, 'program Old;'#13#10#13#10'uses'#13#10 + string.Join(','#13#10, Members) + ';'#13#10#13#10'begin'#13#10'end.'#13#10, TEncoding.ASCII);
  TDLEngine.Run(['index', '--project', Program_, '--db', TPath.Combine(FWork, OLD + '.sqlite')], FWork);
end;

procedure TDLTV311UiFaultsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  for var Project in [LIBRARY_NAME, APP] do
    TDLEngine.Run(['index', TPath.Combine(FWork, 'src\' + Project), '--db', TPath.Combine(FWork, Project + '.sqlite')], FWork);
  MakeOldProject;
  FWithLibrary:= LintAll(APP, True, True);
  FWithout:= LintAll(APP, True, False);
  FOld:= LintAll(OLD, True, False);
end;

procedure TDLTV311UiFaultsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function Collect(const pJson, pRule: string; const pTake: TFunc<TJSONValue, string>): string;
begin
  var Doc:= TJSONObject.ParseJSONValue(pJson);
  var Names:= TList<string>.Create;
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson.Substring(0, SHOWN));
    for var Item in TJSONArray(Doc) do
      if Item.GetValue<string>('rule', '') = pRule then
        Names.Add(pTake(Item));
    Names.Sort;
    Result:= string.Join(' ', Names.ToArray);
  finally
    Names.Free;
    Doc.Free;
  end;
end;

{ `uResult.HitCancel uResult.HitKind`: the first word of the message is the control. }
class function TDLTV311UiFaultsTest.Forms(const pJson, pRule: string): string;
begin
  Result:= Collect(pJson, pRule,
    function(pItem: TJSONValue): string
    begin
      Result:= TPath.GetFileNameWithoutExtension(pItem.GetValue<string>('file_path', '')) + '.' + pItem.GetValue<string>('message', '').Split([' ', ':'])[0];
    end);
end;

class function TDLTV311UiFaultsTest.Lines(const pJson, pRule: string): string;
begin
  Result:= Collect(pJson, pRule,
    function(pItem: TJSONValue): string
    begin
      Result:= Format('%s:%.3d', [TPath.GetFileName(pItem.GetValue<string>('file_path', '')), pItem.GetValue<Integer>('start_line', 0)]);
    end);
end;

function TDLTV311UiFaultsTest.Marked(const pRule: string): string;
begin
  var Places:= TList<string>.Create;
  try
    for var Path in TDirectory.GetFiles(TPath.Combine(FWork, 'src\' + APP), '*.pas') do
    begin
      var Text:= TFile.ReadAllLines(Path);
      for var I:= 0 to High(Text) do
        if Text[I].EndsWith(MARK + pRule) then
          Places.Add(Format('%s:%.3d', [TPath.GetFileName(Path), I + 1]));
    end;
    Places.Sort;
    Result:= string.Join(' ', Places.ToArray);
  finally
    Places.Free;
  end;
end;

procedure TDLTV311UiFaultsTest.FormFindings(const pRule, pExpected: string);
begin
  Assert.AreEqual(pExpected, Forms(FWithLibrary, pRule), 'with a library');
  Assert.AreEqual(pExpected, Forms(FWithout, pRule), 'without a library');
  Assert.AreEqual(pExpected, Forms(FOld, pRule), 'as a Delphi 5 project');
end;

procedure TDLTV311UiFaultsTest.CodeFindings(const pRule: string);
begin
  var Expected:= Marked(pRule);
  Assert.AreNotEqual('', Expected, 'the fixture has a marked line');
  Assert.AreEqual(Expected, Lines(FWithLibrary, pRule), 'with a library');
  Assert.AreEqual(Expected, Lines(FWithout, pRule), 'without a library');
  Assert.AreEqual(Expected, Lines(FOld, pRule), 'as a Delphi 5 project');
end;

procedure TDLTV311UiFaultsTest.InputNamesTheOthers;
begin
  Assert.Contains(FWithLibrary, 'The same for AmountEdit in this routine');
end;

procedure TDLTV311UiFaultsTest.Defaults;
begin
  var Plain:= LintAll(APP, False, True);
  for var Rule in NEW_RULES do
    if TArray.Contains<string>(ON_RULES, Rule) then
      Assert.AreNotEqual('', Lines(Plain, Rule), Rule + ' is ON')
    else
      Assert.AreEqual('', Lines(Plain, Rule), Rule + ' is OFF');
  var Known:= TDLEngine.Run(['rules', '--json', '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut;
  for var Rule in NEW_RULES do
    Assert.Contains(Known, '"' + Rule + '"');
end;

const
  OLD_RULE = 'unconnected-control';
  NEW_RULE = 'command-does-nothing';
  STALE_RULE = 'review-marker-stale';
  UNUSED_RULE = 'review-marker-unused';
  PLACE_RULE = 'dfm-form-off-screen';
  DIALOG_RULE = 'dfm-dialog-position';
  WIRED = '    OnClick = GoClick~';
  IDLE_FIELD = '    IdleButton: TButton;';
  NOTE_FIELD = '    NoteEdit: TEdit;';
  MARK_UNIT = 'unit Um;~interface~uses~  Vcl.Forms, Vcl.StdCtrls;~type~  TFm = class(TForm)~    GoButton: TButton;~%s~%s~' +
    '    procedure GoClick(Sender: TObject);~  end;~implementation~{$R *.dfm}~procedure TFm.GoClick(Sender: TObject);~begin~  Close;~end;~end.~';
  MARK_FORM = 'object Fm: TFm~  object GoButton: TButton~    OnClick = GoClick~  end~  object IdleButton: TButton~    Caption = ''Idle''~%s  end~' +
    '  object NoteEdit: TEdit~    Text = ''~  end~end~';

procedure TDLTV311OldMarkTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
end;

procedure TDLTV311OldMarkTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

{ The hash looks at the code of the line, so the line without a comment gives it. }
class function TDLTV311OldMarkTest.MarkOf(const pField, pRule: string): string;
begin
  if pRule = '' then
    Exit('');
  var Hash:= TReviewMarkers.HashWindow([pField], 0);
  Result:= Format(' // dl:ok %s@%s -- a drawing', [pRule, Hash]);
end;

function TDLTV311OldMarkTest.Counts(const pButton, pEdit, pClick, pConfig: string; const pWholeProject: Boolean): string;
begin
  var Folder:= TPath.Combine(FWork, 'app');
  var Settings:= TPath.Combine(FWork, 'lint.json');
  var Index:= TPath.Combine(FWork, 'm.sqlite');
  TDirectory.CreateDirectory(Folder);
  TFile.WriteAllText(TPath.Combine(Folder, 'Um.pas'), Format(MARK_UNIT, [pButton, pEdit]).Replace('~', #13#10), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Folder, 'Um.dfm'), Format(MARK_FORM, [pClick]).Replace('~', #13#10), TEncoding.ASCII);
  TFile.WriteAllText(Settings, pConfig, TEncoding.ASCII);
  TDLEngine.Run(['index', Folder, '--db', Index], FWork);
  var Arguments: TArray<string>:= ['lint', TPath.Combine(Folder, 'Um.pas')];
  if pWholeProject then
    Arguments:= ['lint-all'];
  var Found:= TDLJson.Findings(TDLEngine.Run(Arguments + ['--db', Index, '--config', Settings, '--json'], FWork).StdOut);
  Result:= Format('%d %d %d %d', [Found.CountOf(NEW_RULE), Found.CountOf(OLD_RULE), Found.CountOf(STALE_RULE), Found.CountOf(UNUSED_RULE)]);
end;

procedure TDLTV311OldMarkTest.ButtonMark(const pMark, pExpected: string);
begin
  for var Whole:= False to True do
    Assert.AreEqual(pExpected, Counts(IDLE_FIELD + MarkOf(IDLE_FIELD, pMark), NOTE_FIELD, '', '{}', Whole), BoolToStr(Whole, True));
end;

procedure TDLTV311OldMarkTest.OldNameIsStillChecked;
const
  WRONG = '@1234';
begin
  var Good:= TReviewMarkers.HashWindow([IDLE_FIELD], 0);
  var Old:= IDLE_FIELD + MarkOf(IDLE_FIELD, OLD_RULE);
  Assert.AreEqual('1 1 1 0', Counts(Old.Replace('@' + Good, WRONG), NOTE_FIELD, '', '{}', True), 'another line was reviewed');
  Assert.AreEqual('0 1 0 1', Counts(Old, NOTE_FIELD, WIRED, '{}', True), 'the button works now');
  Assert.AreEqual('1 1 1 1', Counts(Old.Replace(' --', ', ' + NEW_RULE + WRONG + ' --'), NOTE_FIELD, '', '{}', True), 'the new name decides');
  Assert.AreEqual('1 1 0 1', Counts(IDLE_FIELD, NOTE_FIELD + MarkOf(NOTE_FIELD, NEW_RULE), '', '{}', True), 'the new name on an input control');
  Assert.AreEqual('1 0 0 0', Counts(IDLE_FIELD, NOTE_FIELD + MarkOf(NOTE_FIELD, OLD_RULE), '', '{}', True), 'the old name on an input control');
end;

procedure TDLTV311OldMarkTest.RuleOff_MarkIsKept;
const
  OFF = '{"disabled": ["command-does-nothing"]}';
begin
  Assert.AreEqual('0 1 0 0', Counts(IDLE_FIELD, NOTE_FIELD, '', OFF, True), 'the setting works');
  Assert.AreEqual('0 1 0 0', Counts(IDLE_FIELD + MarkOf(IDLE_FIELD, OLD_RULE), NOTE_FIELD, '', OFF, True));
end;

procedure TDLTV311OldMarkTest.EditorAgrees;
begin
  var Good:= TReviewMarkers.HashWindow([IDLE_FIELD], 0);
  var Marked: TArray<string>:= [IDLE_FIELD + MarkOf(IDLE_FIELD, OLD_RULE)];
  Assert.IsTrue(MarkSuppresses(Marked, NEW_RULE, 1, 1, Good), 'dl:ok');
  Assert.IsFalse(MarkSuppresses(Marked, 'hanging-handler', 1, 1, Good), 'another rule');
  Assert.IsTrue(MarkSuppresses([IDLE_FIELD + ' // drag-lint:ignore ' + OLD_RULE], NEW_RULE, 1, 1, Good), 'ignore');
  Assert.IsFalse(MarkSuppresses([NOTE_FIELD + ' // drag-lint:ignore ' + NEW_RULE], OLD_RULE, 1, 1, Good), 'not the other way');
end;

procedure TDLTV311OldMarkTest.OnePlaceOneFinding;

  function At(const pRule: string; const pLine: Integer): TLintFinding;
  begin
    Result:= Default(TLintFinding);
    Result.RuleId:= pRule;
    Result.FilePath:= 'Um.dfm';
    Result.StartLine:= pLine;
  end;

  function Left(const pLive: Boolean): string;
  begin
    var Places: TArray<string>:= nil;
    for var Finding in DropSupersededTwins([At(PLACE_RULE, 1), At(DIALOG_RULE, 1), At(PLACE_RULE, 2), At(NEW_RULE, 2)],
      function(pRule: string): Boolean
      begin
        Result:= pLive or (pRule <> DIALOG_RULE);
      end) do
      Places:= Places + [Format('%s:%d', [Finding.RuleId, Finding.StartLine])];
    Result:= string.Join(' ', Places);
  end;

begin
  Assert.AreEqual(Format('%s:1 %s:2 %s:2', [DIALOG_RULE, PLACE_RULE, NEW_RULE]), Left(True), 'both rules run');
  Assert.AreEqual(Format('%s:1 %s:1 %s:2 %s:2', [PLACE_RULE, DIALOG_RULE, PLACE_RULE, NEW_RULE]), Left(False), 'only the place rule is kept');
end;

procedure TDLTV311OldMarkTest.ConversionOnce(const pConfig: string; const pMarked: Boolean; const pExpected: string);
const
  ASK_RULE = 'input-text-not-checked';
  ANY_RULE = 'unchecked-conversion';
  FIRST = '  FCount := StrToInt(CountEdit.Text);';
  ASK_UNIT = 'unit Ua;~interface~uses~  System.SysUtils, Vcl.Forms, Vcl.StdCtrls;~type~  TFa = class(TForm)~    CountEdit: TEdit;~    GoButton: TButton;~' +
    '    procedure GoClick(Sender: TObject);~  private~    FCount: Integer;~  end;~implementation~{$R *.dfm}~procedure TFa.GoClick(Sender: TObject);~begin~%s~' +
    '  FCount := StrToInt(CountEdit.Text) + StrToInt(ParamStr(1));~  FCount := StrToInt(ParamStr(1));~end;~end.~';
  ASK_FORM = 'object Fa: TFa~  object CountEdit: TEdit~    Text = ''~  end~  object GoButton: TButton~    OnClick = GoClick~  end~end~';
begin
  TDirectory.CreateDirectory(TPath.Combine(FWork, 'ask'));
  var Shown:= FIRST;
  if pMarked then
    Shown:= FIRST + MarkOf(FIRST, ANY_RULE);
  TFile.WriteAllText(TPath.Combine(FWork, 'ask\Ua.pas'), Format(ASK_UNIT, [Shown]).Replace('~', #13#10), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FWork, 'ask\Ua.dfm'), ASK_FORM.Replace('~', #13#10), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FWork, 'lint.json'), pConfig, TEncoding.ASCII);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'ask'), '--db', TPath.Combine(FWork, 'a.sqlite')], FWork);
  var Found:= TDLJson.Findings(TDLEngine.Run(['lint-all', '--db', TPath.Combine(FWork, 'a.sqlite'), '--config', TPath.Combine(FWork, 'lint.json'), '--json'], FWork).StdOut);
  Assert.AreEqual(pExpected, Format('%d %d %d %d', [Found.CountOf(ASK_RULE), Found.CountOf(ANY_RULE), Found.CountOf(STALE_RULE), Found.CountOf(UNUSED_RULE)]), Found.Summary);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311OldMarkTest);
  TDUnitX.RegisterTestFixture(TDLTV311UiFaultsTest);

end.
