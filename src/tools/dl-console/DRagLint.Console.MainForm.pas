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
  Vcl.ComCtrls,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.Menus,
  Vcl.StdCtrls,
  DRagLint.Console.Model,
  DRagLint.Console.ChartsTab,
  DRagLint.Console.McpTab,
  DRagLint.Console.RuleTab,
  DRagLint.Console.FormCheck,
  DRagLint.Console.SettingsTab,
  DRagLint.Console.FileTab,
  DRagLint.Console.Handover,
  DRagLint.Console.IndexWatch,
  DRagLint.Console.Question,
  DRagLint.Console.ProjectBar,
  DRagLint.Console.CommandList,
  DRagLint.Console.SearchBox,
  DragLint.Plugin.CommandSearch,
  DRagLint.Console.ParamForm,
  DRagLint.Console.RunPanel;

const
  /// <summary>Private message of the main window: show what a later start handed over.</summary>
  WM_SHOW_REQUEST = WM_APP + 21;

type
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
    tsFile: TTabSheet;
    tsCharts: TTabSheet;
    tsSettings: TTabSheet;
    tsMcp: TTabSheet;
    tsRules: TTabSheet;
    tsFormCheck: TTabSheet;
    mnuMain: TMainMenu;
    mniOptions: TMenuItem;
    mniAskBeforeWrites: TMenuItem;
    mniSettings: TMenuItem;
    mniSource: TMenuItem;
    mniFormatMethod: TMenuItem;
    mniUndoChange: TMenuItem;
    /// <summary>Source > Format this method: shows the method of the Current file tab before and after formatting; writes nothing.</summary>
    /// <param name="Sender">The menu item.</param>
    procedure mniFormatMethodClick(Sender: TObject);
    /// <summary>Source > Undo the last change: takes back what drag-lint wrote last, a formatted method or a repair of lint --fix. The file is that of
    /// the repair just run on the Commands tab, else the one of the Current file tab.</summary>
    /// <param name="Sender">The menu item.</param>
    procedure mniUndoChangeClick(Sender: TObject);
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
  protected
    /// <summary>Marks the window, so that a later start of the console finds it.</summary>
    procedure CreateWnd; override;
  strict private
    FEngineHint: string;
    FEngine: string;
    FTestNames: Boolean;
    FStateFile: string;
    FSettingsTab: TDLSettingsTab;
    FMcpTab: TDLMcpTab;
    FRuleTab: TDLRuleTab;
    FFormCheck: TDLFormCheckPage;
    FChartsTab: TDLChartsTab;
    FFileTab: TDLFileTab;
    FRequest: TDLRequest;
    FRequestPlaced: Boolean;  { the project of the file is settled }
    FWatch: TDLIndexWatch;
    FWatched: string;
    FRefresh: TButton;
    FLastCommand: string;
    FOpening: Boolean;       { the database of the project is being looked up }
    FOpenWith: string;       { --open-with wins over the remembered editor, and is not remembered }
    FState: string;
    FCommandsFile: string;
    FSaveTo: string;
    FForms: TArray<TDLCommandForm>;
    FQuestions: TDLQuestionList;
    procedure ReadSwitches;
    procedure LoadState;
    procedure ChangeState(const pChange: TFunc<string, string>);
    procedure RememberProject(const pProject: string);
    procedure CommandRun(const pText: string);
    procedure LoadEngine;
    procedure ConfigureTabs;
    procedure WatchIndex;
    procedure IndexChanged(pSender: TObject);
    procedure RefreshShown(pSender: TObject);
    procedure EditorChanged(const pCommand: string);
    procedure ShowPlace;
    procedure OpenIndexOf(const pDb: string);
    procedure WMCopyData(var pMsg: TWMCopyData); message WM_COPYDATA;
    procedure WMDestroy(var pMsg: TWMDestroy); message WM_DESTROY;
    procedure WMShowRequest(var pMsg: TMessage); message WM_SHOW_REQUEST;
    procedure ShowPage(const pPage: string);
    procedure ShowRequest(const pCommand: string);
    procedure ShowWaiting;
    procedure Ask(const pArgs: string; const pOnAnswer: TProc<Integer, string>);
    procedure FinishRuleWrites;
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
  System.StrUtils,
  Winapi.Windows,
  DRagLint.Console.Catalog,
  DRagLint.Console.Editors,
  DRagLint.Console.Engine,
  DRagLint.Console.FileFacts,
  DRagLint.Console.Help,
  DRagLint.Console.History,
  DRagLint.Console.HostContext,
  DRagLint.Console.OpenAt,
  DRagLint.Console.Show,
  DRagLint.Console.Ui,
  DRagLint.Report.FormCheckName,
  DRagLint.UI.Theme,
  DragLint.Plugin.ExeResolver,
  DragLint.Plugin.ThemeHook,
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
  SWITCH_VIEW_HOST = '--view-host';
  PROP_MAIN = 'MainForm';

{ TDLConsoleForm }

function ThemeIsDark: Boolean;
begin
  Result := TDLTheme.Mode = dtmDark;
end;

{ A mode forced with --theme goes on to the chart viewer; without one the viewer follows Windows itself, also while it runs. }
procedure PassThemeOn;
var
  Hooks: TThemeHooks;
begin
  Hooks := Default(TThemeHooks);
  if ParseUiSwitches(StartParams).HasTheme then
    Hooks.Dark := ThemeIsDark;
  SetThemeHooks(Hooks);
end;

procedure TDLConsoleForm.FormCreate(Sender: TObject);
begin
  PassThemeOn;
  { EXETHEME25: the system (or --ui-font) UI font on the form, the shared code font on the output pane }
  TDLTheme.ApplyToForm(Self);
  TDLTheme.ApplyCodeFont(RunPanel.memOutput.Font, RunPanel.memOutput.CurrentPPI);
  FQuestions := TDLQuestionList.Create(True);
  { R18: the plugin's option frames see the project in the project bar as the active project }
  DLSetHostContext(TDLConsoleHostContext.Create(function: string begin Result := ProjectBar.Project; end));
  FChartsTab := TDLChartsTab.CreateIn(tsCharts);
  FChartsTab.Align := alClient;
  FChartsTab.OnStatus := RunStatus;
  FFileTab := TDLFileTab.CreateIn(tsFile);
  FFileTab.Align := alClient;
  FFileTab.OnStatus := RunStatus;
  FFileTab.OnChart := ShowRequest;
  ReadSwitches;
  SetTestNames(FTestNames);
  FSettingsTab := TDLSettingsTab.CreateIn(tsSettings);
  FSettingsTab.Align := alClient;
  FSettingsTab.LoadFromStore;
  FSettingsTab.OnAskChanged := SettingsAskChanged;
  FMcpTab := TDLMcpTab.CreateIn(tsMcp);
  FMcpTab.Align := alClient;
  FRuleTab := TDLRuleTab.CreateIn(tsRules, Ask);
  FRuleTab.Align := alClient;
  tsFormCheck.Caption := FORM_CHECK_TITLE;
  FFormCheck := TDLFormCheckPage.Create(Self);
  FFormCheck.Parent := tsFormCheck;
  FFormCheck.Align := alClient;
  FFormCheck.OnStatus := RunStatus;
  FFormCheck.OnFindHost := FChartsTab.FindViewHost;
  FRefresh := TButton.Create(Self);
  FRefresh.Name := 'btnRefreshShown';
  FRefresh.Caption := 'The index has changed. Refresh what is shown (F5)';
  FRefresh.Visible := False;
  FRefresh.Parent := Self;
  FRefresh.Align := alBottom;
  FRefresh.OnClick := RefreshShown;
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
  if FOpenWith = '' then
    FOpenWith := EditorCommand(FState);
  SetOpenCommand(FOpenWith);
  FSettingsTab.ShowEditors(InstalledEditors(FEngine), FOpenWith);
  FSettingsTab.OnEditorChanged := EditorChanged;
  if ProjectBar.Project <> '' then
    OpenProject
  else
    ShowWaiting;
  { last: a driver that finds the main form finds every control marked }
  MarkForTest(Self, PROP_MAIN);
end;

{ A window closed right after Save: the rule is written and allowed before its questions go. The limit is for a query that does not end. }
procedure TDLConsoleForm.FinishRuleWrites;
const
  LIMIT_MS = 20000;
  STEP_MS = 20;
begin
  if (FRuleTab = nil) or not FRuleTab.IsWriting then
    Exit;
  Hide;
  var Started: UInt64 := GetTickCount64;
  while FRuleTab.IsWriting and (GetTickCount64 - Started < LIMIT_MS) do
  begin
    FQuestions.PollAll;
    Sleep(STEP_MS);  // dl:ok sleep-in-vcl@b696 -- the window is hidden and closing, its timer no longer runs
  end;
end;

procedure TDLConsoleForm.FormDestroy(Sender: TObject);
begin
  tmrPoll.Enabled := False;
  FinishRuleWrites;
  DLSetHostContext(nil); { the host's getter reads ProjectBar, which goes with this form }
  FreeAndNil(FWatch);
  FreeAndNil(FQuestions);
end;

procedure TDLConsoleForm.ReadSwitches;
var
  I: Integer;
  Params: TArray<string>;
begin
  Params := StartParams;
  for I := 1 to High(Params) do
    if SameText(Params[I], SWITCH_TEST_NAMES) then
      FTestNames := True
    else if SameText(Params[I - 1], SWITCH_ENGINE) then
      FEngineHint := Params[I]
    else if SameText(Params[I - 1], SWITCH_PROJECT) then
      ProjectBar.Project := Params[I]
    else if SameText(Params[I - 1], SWITCH_STATE) then
      FStateFile := Params[I]
    else if SameText(Params[I - 1], SWITCH_SAVE_TO) then
      FSaveTo := Params[I]
    else if SameText(Params[I - 1], SWITCH_COMMANDS) then
      FCommandsFile := Params[I]
    else if SameText(Params[I - 1], SWITCH_URL_LOG) then
      SetUrlLog(Params[I])
    else if SameText(Params[I - 1], SWITCH_OPEN_LOG) then
      SetOpenLog(Params[I])
    else if SameText(Params[I - 1], SWITCH_OPEN_WITH) then
      FOpenWith := Params[I]
    else if SameText(Params[I - 1], SWITCH_VIEW_HOST) then
      FChartsTab.ViewHostHint := Params[I];
  FRequest := RequestOfLine(string(GetCommandLine));
end;

{ What the window remembers: the file of --state, else the user's own; a test run (--test-names) without --state keeps nothing,
  so the GUI tests never touch the owner's history. The last project comes back when its file still exists. }
procedure TDLConsoleForm.LoadState;
begin
  if FStateFile = '' then
    FStateFile := if FTestNames then '' else HistoryFile;
  if FStateFile = '' then
    Exit;
  try
    FState := LoadHistory(FStateFile);
  except
    on E: Exception do  { held or damaged: the window opens without a history, and the file stays as it is }
      lblStatus.Caption := 'history not read: ' + E.Message;
  end;
  ProjectBar.Recent := RecentProjects(FState);
  if (ProjectBar.Project = '') and TFile.Exists(LastProject(FState)) then
    ProjectBar.Project := LastProject(FState);
end;

{ One change of what the window remembers. It is made to the file as it is now, so that a second console loses nothing; when the
  file cannot be read it is not written, and the change lasts until the window closes. }
procedure TDLConsoleForm.ChangeState(const pChange: TFunc<string, string>);
var
  LNow: string;
begin
  try
    LNow := pChange(LoadHistory(FStateFile));
    SaveHistory(FStateFile, LNow);
    FState := LNow;
  except
    on E: Exception do  { a locked or full disk must not stop the window }
    begin
      FState := pChange(FState);
      lblStatus.Caption := 'history not saved: ' + E.Message;
    end;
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
    ChangeState(
      function(pState: string): string
      begin
        Result := SetAlwaysRunWrites(pState, pOn);
      end);
end;

procedure TDLConsoleForm.RememberAlwaysRunWrites(pSender: TObject);
begin
  ShowAlwaysRunWrites(RunPanel.AlwaysRunWrites);
end;

procedure TDLConsoleForm.SettingsAskChanged(pSender: TObject);
begin
  ShowAlwaysRunWrites(not FSettingsTab.AskBeforeWrites);
end;

procedure TDLConsoleForm.mniFormatMethodClick(Sender: TObject);
begin
  pcMain.ActivePage := tsFile;
  FFileTab.FormatMethod;
end;

procedure TDLConsoleForm.mniUndoChangeClick(Sender: TObject);
begin
  var FileName: string := if pcMain.ActivePage = tsCommands then RepairedFile(FLastCommand) else '';
  if FileName = '' then
  begin
    pcMain.ActivePage := tsFile;
    FFileTab.UndoFormat;
  end
  else if not RunPanel.RunText('drag-lint undo-change --in ' + QuoteArg(FileName)) then
    lblStatus.Caption := 'not run: a command is still running, or there is no engine';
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
  ChangeState(
    function(pState: string): string
    begin
      Result := SetLastProject(pState, pProject);
    end);
  ProjectBar.Recent := RecentProjects(FState);
  RunPanel.History := CommandsOf(FState, pProject);
end;

procedure TDLConsoleForm.CommandRun(const pText: string);
begin
  FLastCommand := pText;
  if (FStateFile = '') or (Trim(ProjectBar.Project) = '') then
    Exit;
  ChangeState(
    function(pState: string): string
    begin
      Result := AddCommand(pState, ProjectBar.Project, pText);
    end);
  RunPanel.History := CommandsOf(FState, ProjectBar.Project);
end;

procedure TDLConsoleForm.LoadEngine;
var
  Tried: TArray<string>;
  Notice: string;
begin
  FEngine := LocateEngine(FEngineHint, TPath.GetDirectoryName(ParamStr(0)), Tried);
  RunPanel.Engine := FEngine;
  UseEngine(FEngine);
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
  FOpening := True;
  Ask('resolve-dbs --project ' + QuoteArg(Project) + ' --json',
    procedure(pExit: Integer; pText: string)
    var
      Db: string;
    begin
      if not SameText(ProjectBar.Project, Project) then
        Exit;  // another project was opened meanwhile
      FOpening := False;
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
  FFileTab.Configure(FEngine, ProjectBar.Db);
  FRuleTab.Configure(FEngine, ProjectBar.Db);
  FFormCheck.Configure(FEngine, ProjectBar.Db);
  WatchIndex;
end;

procedure TDLConsoleForm.ShowPage(const pPage: string);
begin
  pcMain.ActivePage := tsCharts;
  FChartsTab.ShowPage(pPage, TPath.GetFileNameWithoutExtension(pPage));
end;

{ What another program asked for waits until the project's database is known, then runs once. }
procedure TDLConsoleForm.ShowWaiting;
var
  Request: TDLRequest;
begin
  if (FRequest.FileName <> '') and not FRequestPlaced then
  begin
    ShowPlace;
    Exit;
  end;
  Request := FRequest;
  FRequest := Default(TDLRequest);
  FRequestPlaced := False;
  if Request.FileName <> '' then
  begin
    pcMain.ActivePage := tsFile;
    FFileTab.ShowAt(Request.FileName, Request.Line, Request.Column, Request.Word, Request.Notice);
    if Request.Received <> '' then
      FFileTab.ShowLines(UnreadableFileLines(Request))
    else if Request.Format then
      FFileTab.FormatMethod;
  end;
  if Request.Show <> '' then
    ShowRequest(Request.Show);
end;

{ An old IDE names the file, not the project: the engine's manifest knows the project, else the nearest index above the file.
  The open project stays when it holds the file, or when the request names a project itself. }
procedure TDLConsoleForm.ShowPlace;
var
  Place: string;
begin
  FRequestPlaced := True;
  Place := FRequest.FileName;
  if (FEngine = '') or (FRequest.Project <> '') then
  begin
    ShowWaiting;
    Exit;
  end;
  Ask('resolve-dbs --in ' + QuoteArg(Place) + ' --json',
    procedure(pExit: Integer; pText: string)
    var
      Dbs: TArray<string>;
      Db: string;
    begin
      if FRequest.FileName <> Place then
        Exit;  // a newer request has its own answer coming
      Dbs := ResolvedDbs(pText);
      if Dbs = nil then
      begin
        Db := DbNear(Place);
        if Db <> '' then
          Dbs := [Db];
      end;
      if (Dbs = nil) or MatchText(Trim(ProjectBar.Db), Dbs) then
        ShowWaiting
      else
        OpenIndexOf(Dbs[0]);
    end);
end;

procedure TDLConsoleForm.OpenIndexOf(const pDb: string);
begin
  ProjectBar.Project := ProjectOfDb(pDb);
  if ProjectBar.Project <> '' then
    OpenProject
  else
  begin
    ProjectBar.Db := pDb;
    ConfigureTabs;
    ShowWaiting;
  end;
end;

{ A later start of the console hands its request over (DRagLint.Console.Handover). The sender waits, so the work is posted. }
procedure TDLConsoleForm.WMCopyData(var pMsg: TWMCopyData);
var
  Request: TDLRequest;
begin
  if (pMsg.CopyDataStruct <> nil) and UnpackRequest(pMsg.CopyDataStruct^, Request) then
  begin
    FRequest := Request;
    FRequestPlaced := False;
    PostMessage(Handle, WM_SHOW_REQUEST, 0, 0);
    pMsg.Result := 1;
  end
  else
    inherited;
end;

procedure TDLConsoleForm.WMShowRequest(var pMsg: TMessage);
begin
  if IsIconic(Handle) then
    ShowWindow(Handle, SW_RESTORE);
  SetForegroundWindow(Handle);
  if (FRequest.Project <> '') and not SameText(FRequest.Project, Trim(ProjectBar.Project)) then
  begin
    ProjectBar.Project := FRequest.Project;
    OpenProject;
  end
  else if not FOpening then { else the answer about the project's database shows it }
    ShowWaiting;
end;

{ A window handle can be made anew; the mark goes with the handle. }
procedure TDLConsoleForm.CreateWnd;
begin
  inherited;
  MarkConsoleWindow(Handle);
end;

procedure TDLConsoleForm.WMDestroy(var pMsg: TWMDestroy);
begin
  UnmarkConsoleWindow(Handle);
  inherited;
end;

procedure TDLConsoleForm.WatchIndex;
var
  Db: string;
begin
  Db := Trim(ProjectBar.Db);
  if SameText(Db, FWatched) then
    Exit;
  FreeAndNil(FWatch);
  FWatched := Db;
  FRefresh.Visible := False;
  if (Db <> '') and TDirectory.Exists(TPath.GetDirectoryName(Db)) then
    FWatch := TDLIndexWatch.Create(Db, IndexChanged);
end;

{ Only offers: what the user is reading does not change under his eyes. }
procedure TDLConsoleForm.IndexChanged(pSender: TObject);
begin
  FRefresh.Visible := True;
  FRefresh.Top := lblStatus.Top - 1;
end;

procedure TDLConsoleForm.RefreshShown(pSender: TObject);
var
  Plan: TDLShowPlan;
begin
  FRefresh.Visible := False;
  if FWatch <> nil then
    FWatch.Seen;
  if pcMain.ActivePage = tsFile then
    FFileTab.Reload
  else if pcMain.ActivePage = tsCharts then
    FChartsTab.RefreshShown
  else if pcMain.ActivePage = tsCommands then
  begin
    { a command that writes is not run again by a refresh }
    Plan := PlanShow(FLastCommand, Trim(ProjectBar.Project), Trim(ProjectBar.Db));
    if (FLastCommand = '') or (Plan.Refusal <> '') then
      lblStatus.Caption := 'nothing to refresh here'
    else if not RunPanel.RunText('drag-lint ' + Plan.Args) then
      lblStatus.Caption := 'not run: a command is still running, or there is no engine';
  end;
end;

procedure TDLConsoleForm.EditorChanged(const pCommand: string);
begin
  SetOpenCommand(pCommand);
  if FStateFile = '' then
    Exit;
  ChangeState(
    function(pState: string): string
    begin
      Result := SetEditorCommand(pState, pCommand);
    end);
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
  else if Plan.View = svRule then
    pcMain.ActivePage := tsRules
  else if Plan.View = svFile then
  begin
    pcMain.ActivePage := tsFile;
    FFileTab.ShowAt(TPath.GetFullPath(FlagValue(Plan.Args, '--in')), 0, 0, '', '');
  end
  else if Plan.View = svPage then
  begin
    pcMain.ActivePage := tsCharts;
    FChartsTab.RunPage(Plan.Args);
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
begin
  FQuestions.PollAll;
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
  end
  else if pMsg.CharCode = VK_F5 then
  begin
    RefreshShown(FRefresh);
    pHandled := True;
  end;
end;

end.
