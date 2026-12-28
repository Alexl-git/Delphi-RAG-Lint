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
    /// <summary>Without a setting only the rules that are ON report, and each has a row in rules --json.</summary>
    [Test]
    procedure Defaults;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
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
  ON_RULES: TArray<string> = ['dfm-default-caption', 'dfm-control-never-on', 'date-order-fixed-on-screen', 'dfm-resize-leaves-empty', 'input-text-not-checked', 'message-box-in-loop', 'command-does-nothing'];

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

initialization
  TDUnitX.RegisterTestFixture(TDLTV311UiFaultsTest);

end.
