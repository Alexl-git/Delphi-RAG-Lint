unit DRagLint.Console.MainForm;

/// <summary>The window of the DL Console: it joins the four frames (project bar, command list, parameter form, run panel).</summary>
/// <remarks>It knows no verb. The list and the fields come from DRagLint.Console.Model, every answer comes from a
/// spawned engine (DRagLint.Console.Runner). One command runs at a time; the small start-up questions (version, help,
/// resolve-dbs) run beside it.</remarks>

interface

uses
  System.Classes,
  System.SysUtils,
  Winapi.Messages,
  System.Generics.Collections,
  Vcl.ComCtrls,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.Menus,
  Vcl.StdCtrls,
  DRagLint.Console.Model,
  DRagLint.Console.ChartsTab,
  DRagLint.Console.McpTab,
  DRagLint.Console.SettingsTab,
  DRagLint.Console.Runner,
  DRagLint.Console.ProjectBar,
  DRagLint.Console.CommandList,
  DRagLint.Console.SearchBox,
  DragLint.Plugin.CommandSearch,
  DRagLint.Console.ParamForm,
  DRagLint.Console.RunPanel;

type
  /// <summary>A short engine question whose whole answer goes to one handler.</summary>
  /// <remarks>Owned by the form's job list; freeing it cancels the question.</remarks>
  TDLQuestion = class
  strict private
    FRun: TDLEngineRun;
    FText: string;
    FOnAnswer: TProc<Integer, string>;
  public
    /// <summary>Asks the engine.</summary>
    /// <param name="pExe">The engine.</param>
    /// <param name="pArgs">The arguments, quoted.</param>
    /// <param name="pOnAnswer">Receives exit code and output, on the thread that calls Poll.</param>
    constructor Create(const pExe, pArgs: string; const pOnAnswer: TProc<Integer, string>);
    /// <summary>Cancels the question when it is still open.</summary>
    destructor Destroy; override;
    /// <summary>Collects output and delivers the answer once it is complete.</summary>
    /// <returns>True when the question is done and may be freed.</returns>
    function Poll: Boolean;
  end;

  /// <summary>The main window.</summary>
  /// <remarks>The four frames hold the controls and their behaviour; this unit holds what joins them: the engine, the
  /// start-up questions, opening a project.</remarks>
  TDLConsoleForm = class(TForm)
    splCommands: TSplitter;
    ProjectBar: TDLProjectBar;
    SearchBox: TDLSearchBox;
    CommandList: TDLCommandList;
    pnlWork: TPanel;
    splParams: TSplitter;
    ParamForm: TDLParamForm;
    RunPanel: TDLRunPanel;
    lblStatus: TStaticText;
    tmrPoll: TTimer;
    pcMain: TPageControl;
    tsCommands: TTabSheet;
    tsCharts: TTabSheet;
    tsSettings: TTabSheet;
    tsMcp: TTabSheet;
    mnuMain: TMainMenu;
    mniOptions: TMenuItem;
    mniAskBeforeWrites: TMenuItem;
    mniSettings: TMenuItem;
    /// <summary>Options > Settings: shows the Settings tab.</summary>
    /// <param name="Sender">The menu item.</param>
    procedure mniSettingsClick(Sender: TObject);
    /// <summary>Re-reads the plugin's settings when the Settings tab is shown, so a change made in the IDE since shows.</summary>
    /// <param name="Sender">The page control.</param>
    procedure pcMainChange(Sender: TObject);
    /// <summary>Options > Ask before a command that changes files: unticking it is the permanent yes, ticking it revokes that yes.</summary>
    /// <param name="Sender">The menu item (it has already changed its tick).</param>
    procedure mniAskBeforeWritesClick(Sender: TObject);
    /// <summary>Reads the command line switches, registers the console as the option frames' host and looks for the engine.</summary>
    /// <param name="Sender">The form.</param>
    procedure FormCreate(Sender: TObject);
    /// <summary>Ends every engine question this window started and withdraws the option frames' host.</summary>
    /// <param name="Sender">The form.</param>
    procedure FormDestroy(Sender: TObject);
    /// <summary>Moves answers of the small engine questions into the window.</summary>
    /// <param name="Sender">The timer.</param>
    procedure tmrPollTimer(Sender: TObject);
    /// <summary>Ctrl+K and Ctrl+F put the cursor in the command search box.</summary>
    /// <param name="pMsg">The key message.</param>
    /// <param name="pHandled">Set when the key was taken.</param>
    procedure FormShortCut(var pMsg: TWMKey; var pHandled: Boolean);
  strict private
    FEngineHint: string;
    FEngine: string;
    FTestNames: Boolean;
    FStateFile: string;
    FSettingsTab: TDLSettingsTab;
    FMcpTab: TDLMcpTab;
    FChartsTab: TDLChartsTab;
    FShow: string;
    FState: string;
    FCommandsFile: string;
    FSaveTo: string;
    FForms: TArray<TDLCommandForm>;
    FQuestions: TObjectList<TDLQuestion>;
    procedure ReadSwitches;
    procedure LoadState;
    procedure SaveState;
    procedure RememberProject(const pProject: string);
    procedure CommandRun(const pText: string);
    procedure LoadEngine;
    procedure ConfigureTabs;
    procedure ShowPage(const pPage: string);
    procedure ShowRequest(const pCommand: string);
    procedure ShowWaiting;
    procedure Ask(const pArgs: string; const pOnAnswer: TProc<Integer, string>);
    procedure OpenProject;
    procedure ProjectOpenRequested(pSender: TObject);
    procedure DbChanged(pSender: TObject);
    procedure ReloadEngine(pSender: TObject);
    procedure CommandPicked(pSender: TObject; pIndex: Integer);
    procedure FieldsChanged(pSender: TObject);
    procedure ShowCommand;
    procedure LoadSearch;
    procedure SearchRun(pSender: TObject; const pCommand: TDLCatalogCommand);
    procedure RunStatus(const pText: string);
    procedure ShowAlwaysRunWrites(pOn: Boolean);
    procedure SettingsAskChanged(pSender: TObject);
    procedure RememberAlwaysRunWrites(pSender: TObject);
  end;

var
  /// <summary>The one instance, created by the program.</summary>
  DLConsoleForm: TDLConsoleForm;

implementation

{$R *.dfm}

uses
  System.IOUtils,
  Winapi.Windows,
  DRagLint.Console.Catalog,
  DRagLint.Console.Engine,
  DRagLint.Console.Help,
  DRagLint.Console.History,
  DRagLint.Console.HostContext,
  DRagLint.Console.OpenAt,
  DRagLint.Console.Show,
  DRagLint.Console.Ui,
  DRagLint.UI.Theme,
  DragLint.Plugin.HostContext;

const
  SWITCH_ENGINE = '--engine';
  SWITCH_PROJECT = '--project';
  SWITCH_TEST_NAMES = '--test-names';
  SWITCH_STATE = '--state';
  SWITCH_SAVE_TO = '--save-to';
  SWITCH_COMMANDS = '--commands';
  SWITCH_URL_LOG = '--url-log';
  SWITCH_OPEN_LOG = '--open-log';
  SWITCH_OPEN_WITH = '--open-with';
  SWITCH_SHOW = '--show';
  SWITCH_VIEW_HOST = '--view-host';
  PROP_MAIN = 'MainForm';

{ TDLQuestion }

constructor TDLQuestion.Create(const pExe, pArgs: string; const pOnAnswer: TProc<Integer, string>);
begin
  inherited Create;
  FOnAnswer := pOnAnswer;
  FRun := TDLEngineRun.Create(pExe, pArgs);
end;

destructor TDLQuestion.Destroy;
begin
  FRun.Free;
  inherited;
end;

function TDLQuestion.Poll: Boolean;
begin
  Result := FRun.Finished;
  FText := FText + FRun.Drain;
  if Result then
    FOnAnswer(FRun.ExitCode, FText);
end;

{ TDLConsoleForm }

procedure TDLConsoleForm.FormCreate(Sender: TObject);
begin
  { EXETHEME25: the system (or --ui-font) UI font on the form, the shared code font on the output pane }
  TDLTheme.ApplyToForm(Self);
  TDLTheme.ApplyCodeFont(RunPanel.memOutput.Font);
  FQuestions := TObjectList<TDLQuestion>.Create(True);
  { R18: the plugin's option frames see the project in the project bar as the active project }
  DLSetHostContext(TDLConsoleHostContext.Create(function: string begin Result := ProjectBar.Project; end));
  FChartsTab := TDLChartsTab.CreateIn(tsCharts);
  FChartsTab.Align := alClient;
  FChartsTab.OnStatus := RunStatus;
  ReadSwitches;
  SetTestNames(FTestNames);
  FSettingsTab := TDLSettingsTab.CreateIn(tsSettings);
  FSettingsTab.Align := alClient;
  FSettingsTab.LoadFromStore;
  FSettingsTab.OnAskChanged := SettingsAskChanged;
  FMcpTab := TDLMcpTab.CreateIn(tsMcp);
  FMcpTab.Align := alClient;
  ProjectBar.OnOpenProject := ProjectOpenRequested;
  ProjectBar.OnDbChange := DbChanged;
  ProjectBar.OnReloadEngine := ReloadEngine;
  CommandList.OnPick := CommandPicked;
  SearchBox.Attach(CommandList);
  SearchBox.OnRun := SearchRun;
  ParamForm.OnChange := FieldsChanged;
  RunPanel.OnStatus := RunStatus;
  RunPanel.OnCommandRun := CommandRun;
  RunPanel.OnAlwaysRunChanged := RememberAlwaysRunWrites;
  RunPanel.OnPage := ShowPage;
  LoadState;
  ShowAlwaysRunWrites(AlwaysRunWrites(FState));
  RunPanel.SaveTarget := FSaveTo;
  FChartsTab.SaveTarget := FSaveTo;
  if FTestNames then
  begin
    MarkTree(Self);
    MarkMenuForTest(Self, mnuMain);
    FSettingsTab.MarkPages;
    FMcpTab.MarkForTests;
  end;
  LoadEngine;
  if ProjectBar.Project <> '' then
    OpenProject
  else
    ShowWaiting;
  { last: a driver that finds the main form finds every control marked }
  MarkForTest(Self, PROP_MAIN);
end;

procedure TDLConsoleForm.FormDestroy(Sender: TObject);
begin
  tmrPoll.Enabled := False;
  DLSetHostContext(nil); { the host's getter reads ProjectBar, which goes with this form }
  FreeAndNil(FQuestions);
end;

procedure TDLConsoleForm.ReadSwitches;
var
  I: Integer;
begin
  for I := 1 to ParamCount do
    if SameText(ParamStr(I), SWITCH_TEST_NAMES) then
      FTestNames := True
    else if SameText(ParamStr(I - 1), SWITCH_ENGINE) then
      FEngineHint := ParamStr(I)
    else if SameText(ParamStr(I - 1), SWITCH_PROJECT) then
      ProjectBar.Project := ParamStr(I)
    else if SameText(ParamStr(I - 1), SWITCH_STATE) then
      FStateFile := ParamStr(I)
    else if SameText(ParamStr(I - 1), SWITCH_SAVE_TO) then
      FSaveTo := ParamStr(I)
    else if SameText(ParamStr(I - 1), SWITCH_COMMANDS) then
      FCommandsFile := ParamStr(I)
    else if SameText(ParamStr(I - 1), SWITCH_URL_LOG) then
      SetUrlLog(ParamStr(I))
    else if SameText(ParamStr(I - 1), SWITCH_OPEN_LOG) then
      SetOpenLog(ParamStr(I))
    else if SameText(ParamStr(I - 1), SWITCH_OPEN_WITH) then
      SetOpenCommand(ParamStr(I))
    else if SameText(ParamStr(I - 1), SWITCH_VIEW_HOST) then
      FChartsTab.ViewHostHint := ParamStr(I)
    else if SameText(ParamStr(I - 1), SWITCH_SHOW) then
      FShow := ParamStr(I);
end;

{ What the window remembers: the file of --state, else the user's own; a test run (--test-names) without --state keeps nothing,
  so the GUI tests never touch the owner's history. The last project comes back when its file still exists. }
procedure TDLConsoleForm.LoadState;
begin
  if FStateFile = '' then
    FStateFile := if FTestNames then '' else HistoryFile;
  if FStateFile = '' then
    Exit;
  FState := LoadHistory(FStateFile);
  ProjectBar.Recent := RecentProjects(FState);
  if (ProjectBar.Project = '') and TFile.Exists(LastProject(FState)) then
    ProjectBar.Project := LastProject(FState);
end;

procedure TDLConsoleForm.SaveState;
begin
  if FStateFile = '' then
    Exit;
  try
    SaveHistory(FStateFile, FState);
  except
    on E: Exception do  { a locked or full disk must not stop the window }
      lblStatus.Caption := 'history not saved: ' + E.Message;
  end;
end;

{ The permanent yes to a command that changes files lives in the state file, beside the history. It is shown by the
  Options item (ticked = the console asks) and obeyed by the run panel. A console without a state file (a test run)
  keeps it for the session only. }
procedure TDLConsoleForm.ShowAlwaysRunWrites(pOn: Boolean);
begin
  RunPanel.AlwaysRunWrites := pOn;
  mniAskBeforeWrites.Checked := not pOn;
  FSettingsTab.AskBeforeWrites := not pOn;
  if FStateFile <> '' then
  begin
    FState := SetAlwaysRunWrites(FState, pOn);
    SaveState;
  end;
end;

procedure TDLConsoleForm.RememberAlwaysRunWrites(pSender: TObject);
begin
  ShowAlwaysRunWrites(RunPanel.AlwaysRunWrites);
end;

procedure TDLConsoleForm.SettingsAskChanged(pSender: TObject);
begin
  ShowAlwaysRunWrites(not FSettingsTab.AskBeforeWrites);
end;

procedure TDLConsoleForm.mniSettingsClick(Sender: TObject);
begin
  pcMain.ActivePage := tsSettings;
  pcMainChange(pcMain);
end;

procedure TDLConsoleForm.pcMainChange(Sender: TObject);
begin
  if pcMain.ActivePage = tsSettings then
    FSettingsTab.LoadFromStore;
end;

procedure TDLConsoleForm.mniAskBeforeWritesClick(Sender: TObject);
begin
  ShowAlwaysRunWrites(not mniAskBeforeWrites.Checked);
end;

procedure TDLConsoleForm.RememberProject(const pProject: string);
begin
  if FStateFile = '' then
    Exit;
  FState := SetLastProject(FState, pProject);
  SaveState;
  ProjectBar.Recent := RecentProjects(FState);
  RunPanel.History := CommandsOf(FState, pProject);
end;

procedure TDLConsoleForm.CommandRun(const pText: string);
begin
  if (FStateFile = '') or (Trim(ProjectBar.Project) = '') then
    Exit;
  FState := AddCommand(FState, ProjectBar.Project, pText);
  SaveState;
  RunPanel.History := CommandsOf(FState, ProjectBar.Project);
end;

procedure TDLConsoleForm.LoadEngine;
var
  Tried: TArray<string>;
  Notice: string;
begin
  FEngine := LocateEngine(FEngineHint, TPath.GetDirectoryName(ParamStr(0)), Tried);
  RunPanel.Engine := FEngine;
  ConfigureTabs;
  if FEngine = '' then
    ProjectBar.EngineText := 'engine not found; tried: ' + string.Join('; ', Tried)
  else
  begin
    Notice := HoldNotice;
    ProjectBar.EngineText := if Notice <> '' then Notice else 'asking ' + FEngine;
    if Notice = '' then
    begin
      Ask('--version',
        procedure(pExit: Integer; pText: string)
        begin
          ProjectBar.EngineText := pText.Trim + '   ' + FEngine;
        end);
      { console-commands.json beside the engine, else the engine's own --help }
      FForms := if FCommandsFile <> '' then ParseCommandsJson(TFile.ReadAllText(FCommandsFile)) else LoadForms(FEngine, '');
      if FForms <> nil then
      begin
        CommandList.SetForms(FForms);
        LoadSearch;
      end
      else
        Ask('--help',
          procedure(pExit: Integer; pText: string)
          begin
            FForms := LoadForms(FEngine, pText);
            CommandList.SetForms(FForms);
            LoadSearch;
            if FForms = nil then
              lblStatus.Caption := Format('the engine printed no command list (exit %d)', [pExit]);
          end);
    end;
  end;
end;

procedure TDLConsoleForm.Ask(const pArgs: string; const pOnAnswer: TProc<Integer, string>);
begin
  FQuestions.Add(TDLQuestion.Create(FEngine, pArgs, pOnAnswer));
end;

procedure TDLConsoleForm.ProjectOpenRequested(pSender: TObject);
begin
  OpenProject;
end;

procedure TDLConsoleForm.OpenProject;
var
  Project: string;
begin
  Project := Trim(ProjectBar.Project);
  if not TFile.Exists(Project) then
  begin
    lblStatus.Caption := 'project not found: ' + Project;
    ShowWaiting;
    Exit;
  end;
  if FEngine = '' then
    Exit;
  Project := TPath.GetFullPath(Project);
  ProjectBar.Project := Project;
  ProjectBar.Db := '';
  { relative paths in a command, and the engine's .drag-lint.json lookup, start at the project }
  Win32Check(SetCurrentDir(TPath.GetDirectoryName(Project)));
  lblStatus.Caption := 'looking for the database of ' + Project;
  Ask('resolve-dbs --project ' + QuoteArg(Project) + ' --json',
    procedure(pExit: Integer; pText: string)
    var
      Db: string;
    begin
      if not SameText(ProjectBar.Project, Project) then
        Exit;  // another project was opened meanwhile
      Db := DbFromResolveJson(pText);
      if Db = '' then
        Db := ConventionDb(Project);  // a project the manifest does not name
      ProjectBar.Db := Db;
      RememberProject(Project);
      lblStatus.Caption := if TFile.Exists(Db) then 'project opened'
        else 'project opened; its index does not exist yet: run index --project';
      ConfigureTabs;
      ShowWaiting;
    end);
end;

procedure TDLConsoleForm.ConfigureTabs;
begin
  FMcpTab.Configure(FEngine, ProjectBar.Db);
  FChartsTab.Configure(FEngine, ProjectBar.Project, ProjectBar.Db);
end;

procedure TDLConsoleForm.ShowPage(const pPage: string);
begin
  pcMain.ActivePage := tsCharts;
  FChartsTab.ShowPage(pPage, TPath.GetFileNameWithoutExtension(pPage));
end;

{ The command of --show waits until the project's database is known, then runs once. }
procedure TDLConsoleForm.ShowWaiting;
var
  Command: string;
begin
  Command := FShow;
  FShow := '';
  if Command <> '' then
    ShowRequest(Command);
end;

{ "Show this": another program names a command, nobody clicks Run. So only a command that reads is run (PlanShow), and its
  line stands in the window before it starts. A refused one is put into the command line, where the user can judge it. }
procedure TDLConsoleForm.ShowRequest(const pCommand: string);
var
  Plan: TDLShowPlan;
begin
  Plan := PlanShow(pCommand, Trim(ProjectBar.Project), Trim(ProjectBar.Db));
  if Plan.Refusal <> '' then
  begin
    pcMain.ActivePage := tsCommands;
    RunPanel.CommandText := pCommand;
    lblStatus.Caption := 'not run: ' + Plan.Refusal;
  end
  else if Plan.View = svChart then
  begin
    pcMain.ActivePage := tsCharts;
    FChartsTab.RunAsk(Plan.Args);
  end
  else
  begin
    pcMain.ActivePage := tsCommands;
    if not RunPanel.RunText('drag-lint ' + Plan.Args) then
      lblStatus.Caption := 'not run: a command is still running, or there is no engine';
  end;
end;

procedure TDLConsoleForm.ReloadEngine(pSender: TObject);
begin
  FQuestions.Clear;
  LoadEngine;
end;

procedure TDLConsoleForm.DbChanged(pSender: TObject);
begin
  ParamForm.RefreshDefaults(ProjectBar.Project, ProjectBar.Db);
  ConfigureTabs;
end;

procedure TDLConsoleForm.CommandPicked(pSender: TObject; pIndex: Integer);
begin
  ParamForm.ShowForm(FForms[pIndex], ProjectBar.Project, ProjectBar.Db);  // dl:ok index-possibly-out-of-range@3a0d -- REVIEWED 2026-12-18 CONSOLELINT: pIndex is the form index CommandList stored from FForms itself (Data = index + 1)
  ShowCommand;
end;

procedure TDLConsoleForm.FieldsChanged(pSender: TObject);
begin
  ShowCommand;
end;

procedure TDLConsoleForm.ShowCommand;
begin
  RunPanel.CommandText := 'drag-lint ' + ParamForm.CommandArgs;
  RunPanel.RememberReason(RunPanel.CommandText, ParamForm.WriteReason(ProjectBar.Db));
end;

procedure TDLConsoleForm.RunStatus(const pText: string);
begin
  lblStatus.Caption := pText;
end;

procedure TDLConsoleForm.tmrPollTimer(Sender: TObject);
var
  I: Integer;
  Question: TDLQuestion;
begin
  I := 0;
  while I < FQuestions.Count do
  begin
    Question := FQuestions[I];
    if Question.Poll then
      FQuestions.Remove(Question)
    else
      Inc(I);
  end;
end;

{ The search catalogue: console-commands.json (verbs and IDE menu items), else the commands the list holds. }
procedure TDLConsoleForm.LoadSearch;
begin
  SearchBox.SetCatalog(LoadCatalog(if FCommandsFile <> '' then FCommandsFile else CommandsFileFor(FEngine)), FForms);
end;

{ Enter on a verb picks it in the command list, as a click there does; a menu item belongs to the IDE. }
procedure TDLConsoleForm.SearchRun(pSender: TObject; const pCommand: TDLCatalogCommand);
var
  I: Integer;
begin
  if pCommand.Kind = ckMenu then
  begin
    lblStatus.Caption := 'IDE only: ' + pCommand.Path;
    Exit;
  end;
  for I := 0 to High(FForms) do
    if SameText(FForms[I].Words, pCommand.Path) then
    begin
      CommandList.SelectForm(I);
      Exit;
    end;
  lblStatus.Caption := 'not in this engine: ' + pCommand.Path;
end;

procedure TDLConsoleForm.FormShortCut(var pMsg: TWMKey; var pHandled: Boolean);
begin
  if ((pMsg.CharCode = Ord('K')) or (pMsg.CharCode = Ord('F'))) and (GetKeyState(VK_CONTROL) < 0) and (GetKeyState(VK_MENU) >= 0) then
  begin
    SearchBox.FocusBox;
    pHandled := True;
  end;
end;

end.
