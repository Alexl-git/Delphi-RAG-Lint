unit DLT.V290QRule29.Page;

/// <summary>2.9 QRULE29-B: the Own rules tab of the DL Console, driven in its own window.</summary>
/// <remarks>Every step reads the controls again after the click; the message sent proves nothing.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.GuiDriver,
  DLT.V290QRule29.Allowed;

type
  /// <summary>Three classes called TBad.. and one that is not, indexed as a project.</summary>
  [TestFixture]
  [Category('v290qrule29')]
  TDLV290RulePageTest = class
  strict private
    FUser: TDLOwnUserFolder;
    FExe: string;
    FWork: string;
    function Scratch(const pFile: string): string;
    function RuleFile(const pId: string): string;
    function Engine(const pArgs: TArray<string>): Integer;
    function StartArgs(const pName: string): TArray<string>;
    procedure TypeRule(const pApp: TDLGuiApp);
    function WaitAllowed(const pId: string): Boolean;
  public
    /// <summary>Builds the console and the project.</summary>
    [Setup] procedure Setup;
    /// <summary>Gives the user folder back.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Try shows the 3 rows, a row opens its place, Save writes a file rule-check takes and the next run reports.</summary>
    [Test] procedure Gui_TryAndSave;
    /// <summary>A query that writes and one with a wrong column: the reason of the engine, no rows, and nothing is saved.</summary>
    [Test] procedure Gui_BadQueryShowsTheReason;
    /// <summary>A rule that is there already is not overwritten; one saved in this window is.</summary>
    [Test] procedure Gui_SaveKeepsForeignFiles;
    /// <summary>Rules that came with the project are named and run only after the button.</summary>
    [Test] procedure Gui_AllowButton;
    /// <summary>Saving beside rules that are not allowed allows the saved rule and none of them.</summary>
    [Test] procedure Gui_SaveAllowsNoForeignRules;
    /// <summary>The window is closed while the saving still runs: right after the click, or when the file is written and the rule is not allowed
    /// yet. The rule is written and allowed all the same. Control: a Try that is cut off saves nothing.</summary>
    /// <param name="pButton">The button.</param>
    /// <param name="pWaitFor">The text in the window to wait for before it is closed; '' = none.</param>
    /// <param name="pIsSaved">Is there an allowed rule afterwards?</param>
    [Test]
    [TestCase('at once', 'btnRuleSave,,True')]
    [TestCase('file written', 'btnRuleSave,saved: ,True')]
    [TestCase('control', 'btnRuleTry,,False')]
    procedure Gui_CloseDuringSave(const pButton, pWaitFor: string; pIsSaved: Boolean);
    /// <summary>From the command form of the console rule-allow asks before it runs.</summary>
    [Test] procedure Allow_AsksInTheConsole;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.BuiltExes,
  DLT.Temp,
  DRagLint.Console.Writes;

const
  DB_FILE = '_D-RAG\Small.sqlite';
  QUERY = 'SELECT f.path AS file, s.start_line AS line, s.name AS symbol'#13#10'FROM symbols s JOIN files f ON f.id = s.file_id'#13#10
    + 'WHERE s.kind = ''class'' AND s.name LIKE ''TBad%'''#13#10'ORDER BY s.start_line';
  THREE_ROWS = '3 row(s) in ';
  FOREIGN_RULE = '{"id":"own-foreign","title":"came along","severity":"warning","sql":"SELECT path AS file, 1 AS line, path AS message FROM files"}';
  WAIT_MS = 60000;
  STEP_MS = 100;

{ The answer of the engine arrives in the window a moment after its process has ended. }
function Waited(const pCondition: TFunc<Boolean>): Boolean;
begin
  var Until_: UInt64 := GetTickCount64 + WAIT_MS;
  while not pCondition() and (GetTickCount64 < Until_) do
    Sleep(STEP_MS);
  Result := pCondition();
end;

function TDLV290RulePageTest.Scratch(const pFile: string): string;
begin
  Result := TPath.Combine(FWork, pFile);
end;

function TDLV290RulePageTest.RuleFile(const pId: string): string;
begin
  Result := Scratch('_D-RAG\rules\' + pId + '.dlrule.json');
end;

function TDLV290RulePageTest.Engine(const pArgs: TArray<string>): Integer;
begin
  Result := TDLProcess.Run(TDLPaths.EngineExe, pArgs, FWork).ExitCode;
end;

procedure TDLV290RulePageTest.Setup;
begin
  FExe := DlConsoleExe;
  FWork := TPath.Combine(TDLTemp.NewTestDir('V290QRule29', 'page'), 'a b');
  TDirectory.CreateDirectory(FWork);
  FUser := TDLOwnUserFolder.Create(Scratch('user'));
  TFile.WriteAllText(Scratch('Small.dpr'), 'program Small;'#13#10'uses uSmall in ''uSmall.pas'';'#13#10'begin'#13#10'end.'#13#10);
  TFile.WriteAllText(Scratch('uSmall.pas'), 'unit uSmall;'#13#10'interface'#13#10'type'#13#10'  TBadOne = class'#13#10'  end;'#13#10
    + '  TBadTwo = class'#13#10'  end;'#13#10'  TGood = class'#13#10'  end;'#13#10'  TBadThree = class'#13#10'  end;'#13#10'implementation'#13#10'end.'#13#10);
  Assert.AreEqual(0, Engine(['index', '--project', Scratch('Small.dpr'), '--db', Scratch(DB_FILE)]), 'the index');
end;

procedure TDLV290RulePageTest.TearDown;
begin
  FreeAndNil(FUser);
end;

{ The command line of the console: the tab in front, files named after pName. }
function TDLV290RulePageTest.StartArgs(const pName: string): TArray<string>;
begin
  Result := ['--test-names', '--engine', TDLPaths.EngineExe, '--state', Scratch(pName + '.json'), '--project',
    Scratch('Small.dpr'), '--open-log', Scratch(pName + '.log'), '--show', 'rule-check'];
end;

{ Waits for the tab, then types the rule. }
procedure TDLV290RulePageTest.TypeRule(const pApp: TDLGuiApp);
begin
  Assert.IsTrue(pApp.WaitShown('pnlRules'), 'the tab is in front');
  Assert.IsTrue(pApp.WaitNoChildren, 'idle');
  Assert.IsTrue(pApp.Enabled('btnRuleTry'), pApp.Text('lblRuleState'));
  pApp.SetText('edtRuleTitle', 'A type is called bad');
  pApp.SetText('edtRuleMessage', '{symbol} is a bad name');
  pApp.SetText('memRuleSql', QUERY);
end;

{ Save shows 'saved: ' first and then starts rule-allow in a thread: for a moment there is no child process although the answer is
  still open, and closing the window ends the question. So the wait asks the engine itself. }
function TDLV290RulePageTest.WaitAllowed(const pId: string): Boolean;
begin
  Result := Waited(function: Boolean begin Result := Engine(['rule-allow', RuleFile(pId), '--dry-run']) = 0; end);
end;

procedure TDLV290RulePageTest.Gui_TryAndSave;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var App: TDLGuiApp := TDLGuiApp.Create(FExe, StartArgs('try'));
      try
        TypeRule(App);
        Assert.IsTrue(Waited(function: Boolean begin Result := App.TreeCount('trvRuleSchema') > 5; end), 'the tables of the index');
        App.SetText('edtRuleId', 'own-bad-type');
        App.Click('btnRuleTry');
        Assert.IsTrue(App.WaitText('lblRuleState', THREE_ROWS), App.Text('lblRuleState'));
        Assert.AreEqual(3, App.ViewCount('lvwRuleRows'), 'one row for each bad class');
        Assert.IsFalse(TFile.Exists(RuleFile('own-bad-type')), 'a try saves nothing');
        App.DoubleClickRow('lvwRuleRows', 1);
        Assert.IsTrue(Waited(function: Boolean begin Result := TFile.Exists(Scratch('try.log')); end), 'the row was opened');
        Assert.Contains(TFile.ReadAllText(Scratch('try.log')), 'uSmall.pas:6', 'the second row opens its place');
        App.Click('btnRuleSave');
        Assert.IsTrue(App.WaitText('lblRuleState', 'saved: '), App.Text('lblRuleState'));
        Assert.IsTrue(WaitAllowed('own-bad-type'), 'the saved rule is allowed');
        Assert.IsTrue(App.WaitNoChildren, 'idle');
        Assert.IsFalse(App.Shown('pnlRuleAllow'), 'the first own rule needs no question');
      finally
        App.Free;
      end;
    end);
  Assert.AreEqual(0, Engine(['rule-check', RuleFile('own-bad-type'), '--db', Scratch(DB_FILE)]), 'rule-check takes the file');
  var Ran: TDLProcResult := TDLProcess.Run(TDLPaths.EngineExe, ['lint-all', '--db', Scratch(DB_FILE), '--library-db', 'none', '--rule', 'own-bad-type'], FWork);
  Assert.AreEqual(1, Ran.ExitCode, Ran.Both);
  Assert.Contains(Ran.Both, 'TBadThree is a bad name');
end;

procedure TDLV290RulePageTest.Gui_BadQueryShowsTheReason;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var App: TDLGuiApp := TDLGuiApp.Create(FExe, StartArgs('bad'));
      try
        TypeRule(App);
        App.Click('btnRuleTry');
        Assert.IsTrue(App.WaitText('lblRuleState', THREE_ROWS), 'positive control: ' + App.Text('lblRuleState'));
        App.SetText('memRuleSql', 'SELECT no_such_column AS file FROM files');
        App.Click('btnRuleTry');
        Assert.IsTrue(App.WaitText('lblRuleState', 'no_such_column'), App.Text('lblRuleState'));
        Assert.AreEqual(0, App.ViewCount('lvwRuleRows'), 'the old rows are gone');
        App.SetText('memRuleSql', 'DELETE FROM files');
        App.Click('btnRuleSave');
        Assert.IsTrue(App.WaitNoChildren, 'answered');
        Assert.IsTrue(App.WaitText('lblRuleState', 'SELECT'), App.Text('lblRuleState'));
        App.SetText('edtRuleId', '..\x');
        App.Click('btnRuleSave');
        Assert.IsTrue(App.WaitText('lblRuleState', 'a-z, 0-9'), App.Text('lblRuleState'));
      finally
        App.Free;
      end;
    end);
  Assert.IsFalse(TDirectory.Exists(Scratch('_D-RAG\rules')), 'nothing was saved');
end;

procedure TDLV290RulePageTest.Gui_SaveKeepsForeignFiles;
begin
  TDirectory.CreateDirectory(Scratch('_D-RAG\rules'));
  TFile.WriteAllText(RuleFile('own-foreign'), FOREIGN_RULE);
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var App: TDLGuiApp := TDLGuiApp.Create(FExe, StartArgs('keep'));
      try
        TypeRule(App);
        App.SetText('edtRuleId', 'own-foreign');
        App.Click('btnRuleSave');
        Assert.IsTrue(App.WaitText('lblRuleState', 'Not saved'), App.Text('lblRuleState'));
        Assert.AreEqual(FOREIGN_RULE, TFile.ReadAllText(RuleFile('own-foreign')));
        App.SetText('edtRuleId', 'own-mine');
        App.Click('btnRuleSave');
        Assert.IsTrue(App.WaitText('lblRuleState', 'saved: '), App.Text('lblRuleState'));
        Assert.IsTrue(App.WaitNoChildren, 'idle');
        App.SetText('edtRuleTitle', 'A second version');
        App.Click('btnRuleSave');
        Assert.IsTrue(App.WaitNoChildren, 'answered');
        Assert.IsTrue(App.WaitText('lblRuleState', 'saved: '), App.Text('lblRuleState'));
        Assert.Contains(TFile.ReadAllText(RuleFile('own-mine')), 'A second version');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLV290RulePageTest.Gui_AllowButton;
begin
  TDirectory.CreateDirectory(Scratch('_D-RAG\rules'));
  TFile.WriteAllText(RuleFile('own-foreign'), FOREIGN_RULE);
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var App: TDLGuiApp := TDLGuiApp.Create(FExe, StartArgs('allow'));
      try
        TypeRule(App);
        Assert.IsTrue(App.WaitShown('pnlRuleAllow'), 'the question');
        Assert.Contains(App.Text('lblRuleAllow'), 'own-foreign (came along)');
        Assert.AreEqual(1, Engine(['rule-allow', '--db', Scratch(DB_FILE), '--dry-run']), 'opening the page allows nothing');
        App.Click('btnRuleAllow');
        Assert.IsTrue(Waited(function: Boolean begin Result := not App.Shown('pnlRuleAllow'); end), 'the question is gone');
      finally
        App.Free;
      end;
    end);
  Assert.AreEqual(0, Engine(['rule-allow', '--db', Scratch(DB_FILE), '--dry-run']), 'allowed');
end;

procedure TDLV290RulePageTest.Gui_SaveAllowsNoForeignRules;
begin
  TDirectory.CreateDirectory(Scratch('_D-RAG\rules'));
  TFile.WriteAllText(RuleFile('own-foreign'), FOREIGN_RULE);
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var App: TDLGuiApp := TDLGuiApp.Create(FExe, StartArgs('beside'));
      try
        TypeRule(App);
        App.SetText('edtRuleId', 'own-mine');
        App.Click('btnRuleSave');
        Assert.IsTrue(App.WaitText('lblRuleState', 'saved: '), App.Text('lblRuleState'));
        Assert.IsTrue(WaitAllowed('own-mine'), 'the saved rule is allowed');
        Assert.IsTrue(App.WaitNoChildren, 'idle');
        Assert.IsTrue(App.Shown('pnlRuleAllow'), 'the question stays');
        Assert.Contains(App.Text('lblRuleAllow'), 'own-foreign');
        Assert.DoesNotContain(App.Text('lblRuleAllow'), 'own-mine', 'the saved rule needs no question');
      finally
        App.Free;
      end;
    end);
  Assert.AreEqual(1, Engine(['rule-allow', '--db', Scratch(DB_FILE), '--dry-run']), 'not allowed');
  Assert.AreEqual(0, Engine(['rule-allow', RuleFile('own-mine'), '--dry-run']), 'the saved rule is allowed');
end;

procedure TDLV290RulePageTest.Gui_CloseDuringSave(const pButton, pWaitFor: string; pIsSaved: Boolean);
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var App: TDLGuiApp := TDLGuiApp.Create(FExe, StartArgs('close'));
      try
        TypeRule(App);
        App.SetText('edtRuleId', 'own-closed');
        App.Click(pButton);
        if pWaitFor <> '' then
          Assert.IsTrue(App.WaitText('lblRuleState', pWaitFor.Trim), App.Text('lblRuleState'));
        Assert.AreEqual(0, App.Close(WAIT_MS), 'the window closes');
      finally
        App.Free;
      end;
    end);
  Assert.AreEqual(pIsSaved, TFile.Exists(RuleFile('own-closed')), 'the file');
  if pIsSaved then
    Assert.AreEqual(0, Engine(['rule-allow', RuleFile('own-closed'), '--dry-run']), 'the rule is allowed');
end;

procedure TDLV290RulePageTest.Allow_AsksInTheConsole;
begin
  Assert.AreNotEqual('', WriteReason('rule-allow --db a.sqlite'));
  Assert.AreEqual('', WriteReason('rule-allow --db a.sqlite --dry-run'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290RulePageTest);

end.
