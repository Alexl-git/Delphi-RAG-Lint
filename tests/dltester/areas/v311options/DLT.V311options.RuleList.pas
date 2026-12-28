unit DLT.V311options.RuleList;

/// <summary>The rule list of the Lint rules page: search, groups, the buttons, what is saved, and the window itself.</summary>
/// <remarks>Category v311options. The model is tested without a window; fixtures\RuleListHarness.dpr opens the page on a desktop of its own.</remarks>

interface

uses
  DUnitX.TestFramework,
  DragLint.Plugin.RuleListModel;

type
  /// <summary>The list without a window, on a small catalog.</summary>
  [TestFixture]
  [Category('v311options')]
  TDLTV311OptionsModelTest = class
  private
    FModel: TRuleListModel;
    function Hits: string;
  public
    /// <summary>A model with the small catalog and an empty configuration.</summary>
    [Setup] procedure Setup;
    /// <summary>Frees the model.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Parts are found in their order only; an exact name comes first, then its start, then the middle, then the title.</summary>
    [Test]
    [TestCase('order of the hits', 'free;string-free,free-string,not-freed,leak', '|')]
    [TestCase('two parts', 'string free;string-free', '|')]
    [TestCase('the other order', 'free string;free-string', '|')]
    [TestCase('asterisks', '*string*free*;string-free', '|')]
    [TestCase('upper case', 'STRING FREE;string-free', '|')]
    [TestCase('scattered letters', 'sfr;string-free', '|')]
    [TestCase('few letters scattered in a title', 'nsf;leak', '|')]
    [TestCase('many letters are not looked for in a title', 'nsetfr;', '|')]
    [TestCase('nothing', 'zzz;', '|')]
    procedure Search(const pCase: string);
    /// <summary>A group without a hit is gone; the others are open.</summary>
    [Test] procedure GroupsWithoutHitDisappear;
    /// <summary>The buttons and the box of a group switch the shown rules only.</summary>
    [Test] procedure OnlyShownRulesAreSwitched;
    /// <summary>The group line counts its rules and its box has three states.</summary>
    [Test] procedure GroupLine;
    /// <summary>A category with more than 60 rules has a level by subject, and each rule is in exactly one of them.</summary>
    [Test] procedure BigGroupHasSubjects;
    /// <summary>The id and the readable name of a group both find its rules.</summary>
    [Test] procedure GroupIsFoundByIdAndName;
    /// <summary>The words of an id decide the subject; without a known word it is Other.</summary>
    [Test]
    [TestCase('thread before exception', 'exception-escapes-thread;Threads and locks', ';')]
    [TestCase('credential before form', 'dfm-hardcoded-credential;Passwords and encryption', ';')]
    [TestCase('a key of a dictionary is no secret', 'duplicate-dictionary-key;Arrays, lists and enums', ';')]
    [TestCase('whole words only', 'performance-platform;Other', ';')]
    procedure Subject(const pId, pSubject: string);
    /// <summary>Nothing changed: nothing is put into the configuration.</summary>
    [Test] procedure NoChangeNothingApplied;
    /// <summary>A change and its opposite are no change; one change is one entry.</summary>
    [Test] procedure OnlyTheChangeIsApplied;
    /// <summary>A number that is none is refused by name.</summary>
    [Test] procedure BadNumberIsRefused;
  end;

  /// <summary>The page in a window.</summary>
  [TestFixture]
  [Category('v311options')]
  TDLTV311OptionsPageTest = class
  public
    /// <summary>The harness compiles for Win64 and every case passes: speed with 900 rules, keys, buttons, saving, four resolutions, light and dark.</summary>
    [Test] procedure ListInAWindow;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  System.SysUtils,
  DRagLint.Lint.Config,
  DragLint.Plugin.RuleSubjects,
  DLT.T2c4.Common,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.T4e9.Common,
  DLT.Temp;

const
  CATALOG = '{"rules":[' +
    '{"id":"not-freed","category":"life","title":"An object stays","default_severity":"warning","default_enabled":true,"fixable":false,"params":[]},' +
    '{"id":"leak","category":"life","title":"Never set free","default_severity":"warning","default_enabled":true,"fixable":false,"params":[]},' +
    '{"id":"free-string","category":"text","title":"One","default_severity":"hint","default_enabled":true,"fixable":true,"params":[]},' +
    '{"id":"string-free","category":"text","title":"Two","default_severity":"hint","default_enabled":false,"fixable":false,"params":[]},' +
    '{"id":"too-long","category":"size","title":"Three","default_severity":"hint","default_enabled":true,"fixable":false,' +
      '"params":[{"name":"threshold","type":"int","default":"100","rule_scoped":true}]}]}';
  FIXTURES = 'tests\dltester\areas\v311options\fixtures';
  FIT_UNITS = 'tests\dltester\areas\v280idedpi28\fixtures';
  PLUGIN_SRC = 'src\delphi-plugin';
  PAGE = 'DragLint.Plugin.LintOptionsFrame.pas';
  HARNESS = 'RuleListHarness';
  LEAST_CASES = 60;
  TAIL_LINES = 15;
  RUN_MS = 300000;

{ ---- TDLTV311OptionsModelTest ---- }

procedure TDLTV311OptionsModelTest.Setup;
begin
  FModel:= TRuleListModel.Create;
  Assert.AreEqual(5, FModel.LoadCatalog(CATALOG));
  FModel.ShowConfig(Default(TLintConfig));
end;

procedure TDLTV311OptionsModelTest.TearDown;
begin
  FModel.Free;
end;

{ The ids on show, in the order of the list, group lines left out. }
function TDLTV311OptionsModelTest.Hits: string;
begin
  Result:= '';
  for var Row: TRuleRow in FModel.Rows do
    if Row.Rule >= 0 then Result:= Result + (if Result = '' then '' else ',') + FModel.Rules[Row.Rule].Id;
end;

procedure TDLTV311OptionsModelTest.Search(const pCase: string);
begin
  var Parts: TArray<string>:= pCase.Split([';']);
  FModel.Filter(Parts[0], False);
  Assert.AreEqual(Parts[1], Hits);
end;

procedure TDLTV311OptionsModelTest.GroupsWithoutHitDisappear;
begin
  Assert.AreEqual(3, Integer(Length(FModel.Rows)), 'three groups, all closed');
  FModel.Filter('leak', False);
  Assert.AreEqual(2, Integer(Length(FModel.Rows)), 'one group with one rule');
  Assert.AreEqual('Life', FModel.GroupName(FModel.Rows[0].Group));
  FModel.Filter('', False);
  Assert.AreEqual(3, Integer(Length(FModel.Rows)), 'closed again');
end;

procedure TDLTV311OptionsModelTest.OnlyShownRulesAreSwitched;
begin
  FModel.Filter('leak', False);
  FModel.SetShown(False);
  FModel.Filter('', False);
  Assert.IsFalse(FModel.Checked[FModel.IndexOf('leak')]);
  Assert.IsTrue(FModel.Checked[FModel.IndexOf('not-freed')], 'same group, not shown');
  Assert.IsTrue(FModel.Checked[FModel.IndexOf('too-long')]);
  FModel.Filter('not-freed', False);
  FModel.SetGroup(FModel.Rows[0].Group, True);
  Assert.IsFalse(FModel.Checked[FModel.IndexOf('leak')], 'the box of the group does not reach a hidden rule');
  FModel.Filter('', False);
  FModel.DefaultShown;
  Assert.IsTrue(FModel.Checked[FModel.IndexOf('leak')]);
  Assert.IsFalse(FModel.Dirty);
end;

procedure TDLTV311OptionsModelTest.GroupLine;
begin
  var Group: Integer:= -1;
  for var Row: TRuleRow in FModel.Rows do
    if FModel.GroupId(Row.Group) = 'text' then Group:= Row.Group;
  Assert.AreEqual('1 of 2 on', FModel.GroupText(Group));
  Assert.IsTrue(FModel.GroupState(Group) = gsMixed);
  FModel.SetGroup(Group, True);
  Assert.AreEqual('2 of 2 on', FModel.GroupText(Group));
  Assert.IsTrue(FModel.GroupState(Group) = gsOn);
  FModel.SetGroup(Group, False);
  Assert.IsTrue(FModel.GroupState(Group) = gsOff);
end;

procedure TDLTV311OptionsModelTest.BigGroupHasSubjects;
const
  RULE = '{"id":"%s-%d","category":"bug-patterns","title":"T","default_enabled":true}';
begin
  var List: TArray<string>:= [Format(RULE, ['regex', 0])];
  for var I: Integer:= 1 to 30 do List:= List + [Format(RULE, ['string', I]), Format(RULE, ['lock', I])];
  Assert.AreEqual(61, FModel.LoadCatalog('{"rules":[' + string.Join(',', List) + ']}'));
  Assert.AreEqual(1, Integer(Length(FModel.Rows)), 'closed');
  FModel.Fold(0, False);
  Assert.AreEqual(3, Integer(Length(FModel.Rows)), 'the category and two subjects');
  Assert.AreEqual('Bug patterns', FModel.GroupName(0));
  Assert.AreEqual('Strings and text, 31 of 31 on', FModel.GroupName(FModel.Rows[1].Group) + ', ' + FModel.GroupText(FModel.Rows[1].Group));
  Assert.AreEqual('Threads and locks', FModel.GroupName(FModel.Rows[2].Group));
  FModel.SetGroup(FModel.Rows[2].Group, False);
  Assert.AreEqual('31 of 61 on', FModel.GroupText(0));
  FModel.FoldAll(False);
  Assert.AreEqual(61, Integer(Length(Hits.Split([',']))), 'each rule once');
  FModel.Filter('string', False);
  Assert.AreEqual(31, Integer(Length(FModel.Rows)), 'a search shows the category and the 30 hits');
  { one rule less: no second level }
  SetLength(List, 60);
  FModel.LoadCatalog('{"rules":[' + string.Join(',', List) + ']}');
  FModel.Fold(0, False);
  Assert.AreEqual(61, Integer(Length(FModel.Rows)));
end;

procedure TDLTV311OptionsModelTest.GroupIsFoundByIdAndName;
const
  RULE = '{"id":"%s","category":"%s","title":"T","default_enabled":true}';
begin
  FModel.LoadCatalog('{"rules":[' + Format(RULE, ['xx', 'data-flow']) + ',' + Format(RULE, ['yy', 'ui']) + ']}');
  for var Text: string in TArray<string>.Create('data-flow', 'Data flow') do
  begin
    FModel.Filter(Text, False);
    Assert.AreEqual('xx', Hits, Text);
  end;
  for var Text: string in TArray<string>.Create('ui', 'user interface') do
  begin
    FModel.Filter(Text, False);
    Assert.AreEqual('yy', Hits, Text);
  end;
end;

procedure TDLTV311OptionsModelTest.Subject(const pId, pSubject: string);
begin
  Assert.AreEqual(pSubject, SubjectOf(pId));
end;

procedure TDLTV311OptionsModelTest.NoChangeNothingApplied;
begin
  var Cfg: TLintConfig:= Default(TLintConfig);
  FModel.Filter('free', False);
  FModel.Filter('', False);
  Assert.IsFalse(FModel.Dirty);
  Assert.AreEqual(0, Integer(Length(FModel.ApplyTo(Cfg))));
  Assert.AreEqual(0, Integer(Length(Cfg.DisabledIds) + Length(Cfg.EnabledIds) + Length(Cfg.ThresholdPairs)));
end;

procedure TDLTV311OptionsModelTest.OnlyTheChangeIsApplied;
begin
  var Leak: Integer:= FModel.IndexOf('leak');
  var Other: Integer:= FModel.IndexOf('not-freed');
  FModel.Checked[Other]:= False;
  FModel.Checked[Other]:= True;
  Assert.IsFalse(FModel.Dirty, 'there and back');
  FModel.Checked[Leak]:= False;
  FModel.Checked[FModel.IndexOf('string-free')]:= True;
  FModel.SlotText[FModel.SlotsOf(FModel.IndexOf('too-long'))[0]]:= '120';
  Assert.AreEqual(3, FModel.ChangedCount);
  var Cfg: TLintConfig:= Default(TLintConfig);
  Assert.AreEqual(0, Integer(Length(FModel.ApplyTo(Cfg))));
  Assert.AreEqual('leak', string.Join(',', Cfg.DisabledIds));
  Assert.AreEqual('string-free', string.Join(',', Cfg.EnabledIds));
  Assert.AreEqual(120, Integer(Round(Cfg.ThresholdFor('too-long', 0))));
  FModel.Filter('', True);
  Assert.AreEqual(3, FModel.ShownCount, 'only changed ones');
end;

procedure TDLTV311OptionsModelTest.BadNumberIsRefused;
begin
  FModel.SlotText[FModel.SlotsOf(FModel.IndexOf('too-long'))[0]]:= 'many';
  var Cfg: TLintConfig:= Default(TLintConfig);
  var Problems: TArray<string>:= FModel.ApplyTo(Cfg);
  Assert.AreEqual(1, Integer(Length(Problems)));
  Assert.Contains(Problems[0], 'too-long');
end;

{ ---- TDLTV311OptionsPageTest ---- }

procedure TDLTV311OptionsPageTest.ListInAWindow;
begin
  if not TT4eDcc.Available then Assert.Pass('SKIP: RAD Studio is not installed');
  var Work: string:= TDLTemp.NewTestDir('V311options', 'RuleList');
  var Pub: string:= TPath.Combine(Work, 'pub');
  TDirectory.CreateDirectory(Pub);
  var Plug: string:= TDLPaths.Repo(PLUGIN_SRC);
  { the harness fills the page without an engine, so it needs the private parts }
  TFile.WriteAllText(TPath.Combine(Pub, PAGE),
    TRegEx.Replace(TFile.ReadAllText(TPath.Combine(Plug, PAGE), TEncoding.ANSI), '(?m)^  private\r?$', '  public'), TEncoding.ASCII);
  var Units: string:= Pub + ';' + Plug + ';' + TDLPaths.Repo(FIT_UNITS);
  for var Dir: string in TDirectory.GetDirectories(TDLPaths.Repo('src'), '*', TSearchOption.soAllDirectories) do
    if not SameText(Dir, Plug) and not Dir.Contains('\src\tools') and (Length(TDirectory.GetFiles(Dir, '*.pas')) > 0) then
      Units:= Units + ';' + Dir;
  var Build: TDLProcResult:= TT4e9.GatedBat(Work, 'harness_build.bat', ['cd /d "' + TDLPaths.Repo(FIXTURES) + '"',
    'dcc64 -Q -B -LUdesignide -NSSystem;Winapi;System.Win;Vcl;Vcl.Imaging;Data;FireDAC -U"' + Units + '" -E"' + Work + '" -N0"' + Work + '" ' +
    HARNESS + '.dpr']);
  Assert.IsTrue(TT4e9.BuildOk(Build), TT4e9.Tail(Build.StdOut, TAIL_LINES));
  var Catalog: string:= TPath.Combine(Work, 'catalog.json');
  var Engine: TC4Fx:= TC4Fx.Create('v311optionslist');
  try
    TFile.WriteAllText(Catalog, Engine.Run(['rules', '--json']).Out);
  finally
    Engine.Free;
  end;
  var Run: TDLProcResult:= TDLProcess.Run(TPath.Combine(Work, HARNESS + '.exe'), [Catalog], Work, RUN_MS);
  Assert.IsFalse(Run.Both.Contains('[FAIL]'), Run.Both);
  Assert.IsTrue(TRegEx.Matches(Run.Both, '(?m)^\[PASS\]').Count >= LEAST_CASES, Run.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311OptionsModelTest);
  TDUnitX.RegisterTestFixture(TDLTV311OptionsPageTest);

end.
