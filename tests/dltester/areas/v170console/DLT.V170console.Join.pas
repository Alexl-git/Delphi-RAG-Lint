unit DLT.V170console.Join;

/// <summary>The console on the real console-commands.json: what the loader reads beyond the plain fields (writes,
/// exclusive, about, wikiPage, group order) and what the window does with it.</summary>
/// <remarks>White-box on DRagLint.Console.Catalog / Model / Writes; the GUI fixture drives dl-console.exe against a
/// scratch engine folder (hard links to the real engine files plus a small console-commands.json), so the real
/// folder is never written. Category v170console.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The loader and the rules that follow its data.</summary>
  [TestFixture]
  [Category('v170console')]
  TDLTV170ConsoleJoinTest = class
  public
    /// <summary>writes, exclusive, about, wikiPage and the group order reach the form.</summary>
    [Test] procedure Json_ReadsMarks;
    /// <summary>The groups of the tree follow groups[].order, not the order of the verbs.</summary>
    [Test] procedure Groups_FollowJsonOrder;
    /// <summary>With the json, its marks decide: a verb the table would ask for runs when the json says it reads.</summary>
    [Test] procedure Writes_JsonMarkReplacesTable;
    /// <summary>A writing verb asks; a parameter that makes it write asks when given; --dry-run does not.</summary>
    [Test] procedure Writes_JsonVerbParamAndDryRun;
    /// <summary>Owner ruling: index of the chosen project is quiet; a rebuild, a foreign database or a folder asks.</summary>
    [Test] procedure Writes_IndexQuietRuleIsData;
    /// <summary>Without the json the table applies: the same verb asks.</summary>
    [Test] procedure Writes_WithoutJsonTheTableApplies;
    /// <summary>Which alternative is filled; two filled are named.</summary>
    [Test] procedure Exclusive_FilledAndClash;
    /// <summary>The real generated file: every verb loads, the marks are there, nothing writes without a reason.</summary>
    [Test] procedure RealJson_LoadsWithMarks;
    /// <summary>featuregen-ensure rebuilds featuregen when the console model it compiles is newer.</summary>
    [Test] procedure Ensure_WatchesTheConsoleModel;
  end;

  /// <summary>The window on a small json: exclusive fields, confirmation by the json's marks, about and wiki.</summary>
  [TestFixture]
  [Category('v170console')]
  TDLTV170ConsoleJoinGuiTest = class
  strict private
    FExe: string;
    FEngine: string;
    function MakeEngineFolder: string;
  public
    /// <summary>Builds the console and the scratch engine folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Filling one of two exclusive fields switches the other off; emptying it switches it on again.</summary>
    [Test] procedure Gui_ExclusiveFieldsExcludeEachOther;
    /// <summary>A verb the json marks as writing asks first, and Cancel runs nothing.</summary>
    [Test] procedure Gui_JsonWriteAsks;
    /// <summary>A parameter the json marks asks only when it is given.</summary>
    [Test] procedure Gui_JsonParamAsksWhenGiven;
    /// <summary>The json says "format" reads: it runs without a question (the table alone would ask).</summary>
    [Test] procedure Gui_JsonReadMarkRunsSilently;
    /// <summary>The help shows the about line and the wiki page of the command.</summary>
    [Test] procedure Gui_ShowsAboutAndWikiPage;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DRagLint.Console.Model,
  DRagLint.Console.Catalog,
  DRagLint.Console.Writes,
  DLT.GuiDriver,
  DLT.Paths,
  DLT.Process,
  DLT.Temp;

const
  JSON_MARKS = '{"groups":[{"id":"late","title":"Late","order":20},{"id":"early","title":"Early","order":10}],"verbs":['
    + '{"verb":"zzz run","group":"Late","groupId":"late","about":"Does the run","wikiPage":"Zzz-Run",'
    + '"usage":"zzz run [--a] [--b <x>] [--c <y>]","summary":"help","writes":true,"params":['
    + '{"name":"--a","kind":"switch","writes":true},{"name":"--b","arg":"<x>","kind":"value"},'
    + '{"name":"--c","arg":"<y>","kind":"value"}],'
    + '"exclusive":[{"required":true,"alternatives":[["--a"],["--b","--c"]]}]},'
    + '{"verb":"zzz look","group":"Early","groupId":"early","usage":"zzz look","summary":"","params":[]},'
    + '{"verb":"zzz lone","usage":"zzz lone","summary":"","params":[]}]}';
  JSON_INDEX = '{"verbs":[{"verb":"index","usage":"index --project <p> [--db <d>] [--rebuild]","writes":true,"params":['
    + '{"name":"--project","arg":"<p>","kind":"path-file","required":true},{"name":"--db","arg":"<d>","kind":"db"},'
    + '{"name":"--rebuild","kind":"switch"}]},'
    + '{"verb":"index","usage":"index <path> [--db <d>]","writes":true,"params":['
    + '{"name":"","arg":"<path>","kind":"path-dir","required":true},{"name":"--db","arg":"<d>","kind":"db"}]}]}';
  OWN_DB = 'C:\x\own.sqlite';
  JSON_FORMAT = '{"verbs":[{"verb":"format","usage":"format --in <f>","summary":"","params":['
    + '{"name":"--in","arg":"<f>","kind":"path-file","required":true}]}]}';
  JSON_GUI = '{"groups":[{"id":"b","title":"Beta","order":20},{"id":"a","title":"Alpha","order":10}],"verbs":['
    + '{"verb":"zap","group":"Beta","groupId":"b","about":"Zaps the thing","wikiPage":"Zap-Page","usage":"zap [--x <v>]",'
    + '"summary":"zap help","writes":true,"params":[{"name":"--x","arg":"<v>","kind":"value"}]},'
    + '{"verb":"pick","group":"Alpha","groupId":"a","usage":"pick [--one <a>] [--two <b>] [--go]","summary":"pick help",'
    + '"params":[{"name":"--one","arg":"<a>","kind":"value"},{"name":"--two","arg":"<b>","kind":"value"},'
    + '{"name":"--go","kind":"switch","writes":true}],"exclusive":[{"alternatives":[["--one"],["--two"]]}]},'
    + '{"verb":"format","group":"Alpha","groupId":"a","usage":"format --in <f>","summary":"","params":['
    + '{"name":"--in","arg":"<f>","kind":"path-file","required":true}]}]}';
  ENGINE_FILES: array[0..4] of string = ('drag-lint.exe', 'sqlite3.dll', 'tree-sitter.dll', 'tree-sitter-delphi13.dll',
    'tree-sitter-dfm.dll');
  BUILD_MS = 180000;
  MIN_REAL_VERBS = 200;

function OneForm(const pJson: string): TDLCommandForm;
var
  Forms: TArray<TDLCommandForm>;
begin
  Forms := ParseCommandsJson(pJson);
  Assert.IsTrue(Length(Forms) >= 1, 'the json names a verb');
  Result := Forms[0];
end;

{ TDLTV170ConsoleJoinTest }

procedure TDLTV170ConsoleJoinTest.Json_ReadsMarks;
var
  F: TDLCommandForm;
begin
  F := OneForm(JSON_MARKS);
  Assert.IsTrue(F.FromJson, 'FromJson');
  Assert.IsTrue(F.Writes, 'verb writes');
  Assert.AreEqual('Does the run', F.About);
  Assert.AreEqual('Zzz-Run', F.WikiPage);
  Assert.AreEqual(20, F.GroupOrder);
  Assert.IsTrue(F.Params[0].Writes, '--a writes');
  Assert.IsFalse(F.Params[1].Writes, '--b does not');
  Assert.AreEqual<Integer>(1, Length(F.Exclusive));
  Assert.IsTrue(F.Exclusive[0].Required, 'required');
  Assert.AreEqual<Integer>(2, Length(F.Exclusive[0].Alternatives));
  Assert.AreEqual('--b,--c', string.Join(',', F.Exclusive[0].Alternatives[1]));
end;

procedure TDLTV170ConsoleJoinTest.Groups_FollowJsonOrder;
var
  Groups: TArray<TDLGroup>;
begin
  Groups := BuildGroups(ParseCommandsJson(JSON_MARKS), '');
  Assert.AreEqual<Integer>(3, Length(Groups));
  Assert.AreEqual('Early', Groups[0].Name);
  Assert.AreEqual('Late', Groups[1].Name);
  Assert.AreEqual('Other', Groups[2].Name, 'a verb without a group goes last');
end;

procedure TDLTV170ConsoleJoinTest.Writes_JsonMarkReplacesTable;
var
  F: TDLCommandForm;
begin
  Assert.IsTrue(WriteReason('format --in x.pas') <> '', 'positive control: the table asks for format');
  F := OneForm(JSON_FORMAT);
  Assert.AreEqual('', WriteReasonFor(F, ['x.pas'], 'format --in x.pas'), 'the json says format reads');
end;

procedure TDLTV170ConsoleJoinTest.Writes_JsonVerbParamAndDryRun;
var
  F: TDLCommandForm;
begin
  F := OneForm(JSON_MARKS);
  Assert.Contains(WriteReasonFor(F, ['', '', ''], 'zzz run'), 'zzz run');
  Assert.AreEqual('', WriteReasonFor(F, ['', '', ''], 'zzz run --dry-run'), '--dry-run is no write');
  F := OneForm('{"verbs":[{"verb":"zzz go","usage":"zzz go [--go]","params":[{"name":"--go","kind":"switch","writes":true}]}]}');
  Assert.AreEqual('', WriteReasonFor(F, [''], 'zzz go'), 'the parameter is not given');
  Assert.Contains(WriteReasonFor(F, ['1'], 'zzz go --go'), '--go');
end;

procedure TDLTV170ConsoleJoinTest.Writes_IndexQuietRuleIsData;
var
  Forms: TArray<TDLCommandForm>;
begin
  Forms := ParseCommandsJson(JSON_INDEX);
  Assert.IsTrue(Length(QuietRules) >= 1, 'the exception is a table');
  Assert.IsTrue(QuietRules[0].Why <> '', 'with its reason');
  Assert.IsTrue(Forms[0].Writes, 'positive control: the registry marks index as writing');
  Assert.AreEqual('', WriteReasonFor(Forms[0], ['p.dproj', '', ''], 'index --project p.dproj', OWN_DB), 'daily index');
  Assert.AreEqual('', WriteReasonFor(Forms[0], ['p.dproj', OWN_DB, ''], 'index --project p.dproj --db ' + OWN_DB, OWN_DB), 'own db');
  Assert.IsTrue(WriteReasonFor(Forms[0], ['p.dproj', 'C:\x\other.sqlite', ''], 'index --project p.dproj --db C:\x\other.sqlite', OWN_DB) <> '', 'foreign db');
  Assert.IsTrue(WriteReasonFor(Forms[0], ['p.dproj', '', '1'], 'index --project p.dproj --rebuild', OWN_DB) <> '', 'rebuild');
  Assert.IsTrue(WriteReasonFor(Forms[1], ['C:\src', ''], 'index C:\src', OWN_DB) <> '', 'folder index');
  Assert.AreEqual('', WriteReason('index --project p.dproj'), 'the table keeps the daily index quiet too');
  Assert.IsTrue(WriteReason('index --project p.dproj --rebuild') <> '', 'and asks for a typed rebuild');
end;

procedure TDLTV170ConsoleJoinTest.Writes_WithoutJsonTheTableApplies;
var
  F: TDLCommandForm;
begin
  F := ParseUsage('format --in <f>');
  Assert.IsFalse(F.FromJson, 'a usage line is not json');
  Assert.IsTrue(WriteReasonFor(F, ['x.pas'], 'format --in x.pas') <> '', 'ask rather than run silently');
  F := ParseUsage('query --name <X>');
  Assert.AreEqual('', WriteReasonFor(F, ['X'], 'query --name X'), 'a read stays silent');
end;

procedure TDLTV170ConsoleJoinTest.Exclusive_FilledAndClash;
var
  F: TDLCommandForm;
  Msg: string;
begin
  F := OneForm(JSON_MARKS);
  Assert.AreEqual(-1, ExclusiveFilled(F, 0, ['', '', '']));
  Assert.AreEqual(0, ExclusiveFilled(F, 0, ['1', '', '']));
  Assert.AreEqual(1, ExclusiveFilled(F, 0, ['', '', 'y']), 'a later field of the alternative counts');
  Assert.AreEqual(-2, ExclusiveFilled(F, 0, ['1', 'x', '']));
  Assert.AreEqual('', ExclusiveClash(F, ['1', '', '']));
  Msg := ExclusiveClash(F, ['1', 'x', '']);
  Assert.Contains(Msg, '--a');
  Assert.Contains(Msg, '--b');
end;

procedure TDLTV170ConsoleJoinTest.RealJson_LoadsWithMarks;
var
  Forms: TArray<TDLCommandForm>;
  F: TDLCommandForm;
  Writers, Excl, Abouts: Integer;
begin
  Forms := ParseCommandsJson(TFile.ReadAllText(TDLPaths.Repo('features\generated\console-commands.json'), TEncoding.UTF8));
  Assert.IsTrue(Length(Forms) >= MIN_REAL_VERBS, 'verbs: ' + Length(Forms).ToString);
  Writers := 0;
  Excl := 0;
  Abouts := 0;
  for F in Forms do
  begin
    Assert.IsTrue(F.FromJson, F.Words);
    Assert.IsTrue(F.GroupOrder > 0, 'group order of ' + F.Words);
    if F.Writes then
      Inc(Writers);
    if Length(F.Exclusive) > 0 then
      Inc(Excl);
    if F.About <> '' then
      Inc(Abouts);
  end;
  Assert.IsTrue(Writers > 20, 'writers: ' + Writers.ToString);
  Assert.IsTrue(Excl > 5, 'exclusive: ' + Excl.ToString);
  Assert.IsTrue(Abouts > MIN_REAL_VERBS div 2, 'about: ' + Abouts.ToString);
end;

procedure TDLTV170ConsoleJoinTest.Ensure_WatchesTheConsoleModel;
var
  Text: string;
begin
  Text := TFile.ReadAllText(TDLPaths.Repo('tools\featuregen-ensure.ps1'));
  Assert.Contains(Text, 'DRagLint.Console.Model.pas');
end;

{ TDLTV170ConsoleJoinGuiTest }

function TDLTV170ConsoleJoinGuiTest.MakeEngineFolder: string;
var
  Source, Name: string;
begin
  Result := TPath.Combine(TDLTemp.NewTestDir('V170ConsoleJoin', 'engine'), 'eng');
  TDirectory.CreateDirectory(Result);
  Source := ExtractFilePath(TDLPaths.EngineExe);
  for Name in ENGINE_FILES do
    Assert.IsTrue(CreateHardLink(PChar(TPath.Combine(Result, Name)), PChar(TPath.Combine(Source, Name)), nil),
      'hard link ' + Name + ': ' + SysErrorMessage(GetLastError));
  TFile.WriteAllText(CommandsFileFor(TPath.Combine(Result, ENGINE_FILES[0])), JSON_GUI, TEncoding.UTF8);
end;

procedure TDLTV170ConsoleJoinGuiTest.SetupFixture;
var
  R: TDLProcResult;
begin
  FExe := TDLPaths.Repo('src\tools\dl-console\Win64\Debug\dl-console.exe');
  R := TDLProcess.Run(GetEnvironmentVariable('ComSpec'), ['/c', TDLPaths.Repo('build\build_dl_console.bat')], '', BUILD_MS);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  FEngine := TPath.Combine(MakeEngineFolder, ENGINE_FILES[0]);
end;

procedure TDLTV170ConsoleJoinGuiTest.Gui_ExclusiveFieldsExcludeEachOther;
var
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', FEngine]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', 3), 'list from the json');
        App.SelectTreeItem('trvCommands', 'pick');
        Assert.IsTrue(App.WaitControl('prm--one'), 'form');
        Assert.IsTrue(App.Enabled('prm--two'), 'positive control: both on at first');
        App.SetText('prm--one', 'a');
        Assert.IsFalse(App.Enabled('prm--two'), 'the other alternative is off');
        Assert.IsTrue(App.Enabled('prm--one'), 'the filled one stays on');
        App.SetText('prm--one', '');
        Assert.IsTrue(App.Enabled('prm--two'), 'on again when the first is emptied');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV170ConsoleJoinGuiTest.Gui_JsonWriteAsks;
var
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', FEngine]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', 3), 'list from the json');
        { the tree comes from the json at once, while the start-up --version may still run: 'nothing started' below
          counts children, so it waits for that one first (the cause of a red-once, green-on-rerun run) }
        Assert.IsTrue(App.WaitNoChildren, 'the start-up --version ends before the check that counts children');
        App.SelectTreeItem('trvCommands', 'zap');
        Assert.IsTrue(App.WaitControl('prm--x'), 'form');
        App.ClickAsync('btnRun');
        Assert.IsTrue(App.WaitControl('btnConfirmCancel'), 'the question appears; ' + App.Text('lblStatus'));
        Assert.Contains(App.Text('lblConfirmReason'), 'zap');
        App.Click('btnConfirmCancel');
        Assert.IsTrue(App.WaitText('lblStatus', 'not run'), App.Text('lblStatus'));
        Assert.AreEqual(0, App.ChildCount, 'nothing started');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV170ConsoleJoinGuiTest.Gui_JsonParamAsksWhenGiven;
var
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', FEngine]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', 3), 'list from the json');
        App.SelectTreeItem('trvCommands', 'pick');
        Assert.IsTrue(App.WaitControl('prm--go'), 'form');
        App.Click('btnRun');  { --go not given: no question, the engine runs (and refuses the unknown verb) }
        Assert.IsTrue(App.WaitText('lblStatus', 'exit '), 'ran without a question: ' + App.Text('lblStatus'));
        App.Click('prm--go');
        App.ClickAsync('btnRun');
        Assert.IsTrue(App.WaitControl('btnConfirmCancel'), 'asks once --go is given');
        Assert.Contains(App.Text('lblConfirmReason'), '--go');
        App.Click('btnConfirmCancel');
        Assert.IsTrue(App.WaitText('lblStatus', 'not run'), App.Text('lblStatus'));
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV170ConsoleJoinGuiTest.Gui_JsonReadMarkRunsSilently;
var
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', FEngine]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', 3), 'list from the json');
        App.SelectTreeItem('trvCommands', 'format');
        Assert.IsTrue(App.WaitControl('prm--in'), 'form');
        App.SetText('prm--in', TPath.Combine(ExtractFilePath(FEngine), 'nope.pas'));
        App.Click('btnRun');
        Assert.IsTrue(App.WaitText('lblStatus', 'exit '), 'no question: ' + App.Text('lblStatus'));
      finally
        App.Free;
      end;
    end);
end;

procedure TDLTV170ConsoleJoinGuiTest.Gui_ShowsAboutAndWikiPage;
var
  App: TDLGuiApp;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      App := TDLGuiApp.Create(FExe, ['--test-names', '--engine', FEngine]);
      try
        Assert.IsTrue(App.WaitTreeCount('trvCommands', 3), 'list from the json');
        App.SelectTreeItem('trvCommands', 'zap');
        Assert.IsTrue(App.WaitText('memHelp', 'Zaps the thing'), App.Text('memHelp'));
        Assert.Contains(App.Text('memHelp'), 'Zap-Page');
      finally
        App.Free;
      end;
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV170ConsoleJoinTest);
  TDUnitX.RegisterTestFixture(TDLTV170ConsoleJoinGuiTest);

end.
