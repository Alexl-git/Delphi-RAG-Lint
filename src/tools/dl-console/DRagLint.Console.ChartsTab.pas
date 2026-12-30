unit DRagLint.Console.ChartsTab;

/// <summary>The Charts tab of the DL Console: every chart question of the IDE plugin's Reports menu, and the project pages
/// (unit graph, explorer, site, health report, repair order, fonts, replace a font), shown inside the window.</summary>
/// <remarks>The questions are the plugin's own list (DragLint.Plugin.ReportText.REPORT_QUESTIONS), the chart is the plugin's own
/// panel (DragLint.Plugin.ChartView: drag-lint-view.exe, tabs, back / forward, the fall back to the browser). This unit adds the
/// controls around them. The exact command line is always shown, before it runs. Main thread only. Every child has a component
/// name, so the GUI tests find it (--test-names).</remarks>

interface

uses
  System.Classes,
  System.Generics.Collections,
  System.SysUtils,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.StdCtrls,
  DRagLint.Console.Runner,
  DragLint.Plugin.ChartHost,
  DragLint.Plugin.ChartView;

type
  /// <summary>The panel that fills the Charts tab sheet.</summary>
  /// <remarks>Owns the engine run in progress and the viewer; freeing the tab ends both.</remarks>
  TDLChartsTab = class(TPanel)  // dl:ok god-class@1680, high-response@1680 -- REVIEWED 2026-12-25 CONSOLE27: one tab: a field per control it builds in code, and one handler per button; CONSOLE27: one tab: a handler per button
  strict private
    FEngine: string;
    FProject: string;
    FDb: string;
    FViewHostHint: string;
    FSaveTarget: string;
    FQuestion: TComboBox;
    FTarget: TEdit;
    FTo: TEdit;
    FTargetLabel: TLabel;
    FToLabel: TLabel;
    FSizes: TEdit;
    FSizesLabel: TLabel;
    FShow: TButton;
    FCancel: TButton;
    FBack: TButton;
    FForward: TButton;
    FRefresh: TButton;
    FReindex: TButton;
    FSave: TButton;
    FBrowser: TButton;
    FCommand: TEdit;
    FAnswer: TMemo;
    FView: TChartView;
    FPoll: TTimer;
    FRun: TDLEngineRun;
    FRunArgs: string;
    FRunPage: string;
    FRunText: string;
    FRunExit: Integer;
    FRunMode: TChartTabMode;
    FReindexing: Boolean;
    FReindexArgs: string;
    FRetryArgs: string;
    FRetryPage: string;
    FRetryMode: TChartTabMode;
    FLastPage: string;
    FPageArgs: TDictionary<string, string>;
    FOnStatus: TGetStrProc;
    function AddButton(const pName, pCaption: string; pParent: TWinControl; pClick: TNotifyEvent): TButton;
    function AddBar(const pName: string): TPanel;
    function AddLabel(const pCaption: string; pParent: TWinControl; pFocus: TWinControl): TLabel;
    procedure BuildControls;
    procedure FillQuestions;
    procedure SelectQuestion(const pArgs: string);
    procedure QuestionPicked(pSender: TObject);
    procedure TargetKey(pSender: TObject; var pKey: Char);
    procedure ShowClick(pSender: TObject);
    { pPage: index in PAGES }
    procedure ShowProjectPage(pPage: Integer);
    procedure CancelClick(pSender: TObject);
    procedure BackClick(pSender: TObject);
    procedure ForwardClick(pSender: TObject);
    procedure RefreshClick(pSender: TObject);
    procedure ReindexClick(pSender: TObject);
    procedure SaveClick(pSender: TObject);
    procedure BrowserClick(pSender: TObject);
    procedure PageChanged(pSender: TObject);
    procedure Poll(pSender: TObject);
    procedure Status(const pText: string);
    procedure UpdateButtons;
    procedure Start(const pArgs, pPage: string; pMode: TChartTabMode);
    procedure Finished(pExit: Integer; pCancelled: Boolean);
    procedure AnswerArrived;
    procedure Recentre(const pQuestion, pTarget: string);
    procedure ReplaceFonts(const pPlan: string; const pIds: TArray<string>);
    procedure ChooseFont(const pFont: string);
    procedure CodeMapClick(const pEvent: TChartEvent);
    function PickedPage: Integer;
    procedure OpenSource(const pFile: string; pLine: Integer);
    function IndexArgs(pWithProject: Boolean): string;
    function ShownPage: string;
    function ShownArgs: string;
  public
    /// <summary>Builds the tab.</summary>
    /// <param name="pParent">Where the tab sits (it also owns the tab); it must be in a window.</param>
    constructor CreateIn(pParent: TWinControl);
    /// <summary>Ends the engine run, if one is open.</summary>
    destructor Destroy; override;
    /// <summary>Tells the tab which engine, project and database to ask.</summary>
    /// <param name="pEngine">Full path of drag-lint.exe; '' = none found (Show stays off).</param>
    /// <param name="pProject">The project file; '' = none.</param>
    /// <param name="pDb">The database of the project bar.</param>
    /// <remarks>Takes effect with the next question.</remarks>
    procedure Configure(const pEngine, pProject, pDb: string);
    /// <summary>Runs a question that is already a command line.</summary>
    /// <param name="pArgs">The arguments, starting with ask; the caller has judged them (DRagLint.Console.Show.PlanShow).</param>
    /// <returns>False when a question is still running or no engine was found; the status line says so.</returns>
    function RunAsk(const pArgs: string): Boolean;
    /// <summary>Writes a project page that is already a command line without --output, and shows it.</summary>
    /// <param name="pArgs">The site command with --db or --project; the caller has judged it (DRagLint.Console.Show.PlanShow).</param>
    /// <returns>False when a command is still running or no engine was found; the status line says so.</returns>
    /// <remarks>The page goes into a folder under the temporary folder, never into the project.</remarks>
    function RunPage(const pArgs: string): Boolean;
    /// <summary>Shows a page that another command wrote.</summary>
    /// <param name="pPage">The .html file.</param>
    /// <param name="pTitle">The tab title.</param>
    procedure ShowPage(const pPage, pTitle: string);
    /// <summary>The chart viewer this window uses.</summary>
    /// <returns>Full path of drag-lint-view.exe: ViewHostHint, else beside the console, else beside the engine; '' = not there.</returns>
    function FindViewHost: string;
    /// <summary>Draws the chart on screen again.</summary>
    procedure RefreshShown;
    /// <summary>A path of drag-lint-view.exe that wins over the one beside the console or the engine (--view-host).</summary>
    property ViewHostHint: string read FViewHostHint write FViewHostHint;
    /// <summary>The file Save as writes; '' (the default) asks the user with a save dialog.</summary>
    property SaveTarget: string read FSaveTarget write FSaveTarget;
    /// <summary>Raised with the status text.</summary>
    property OnStatus: TGetStrProc read FOnStatus write FOnStatus;
  end;

/// <summary>The file of a chart that is saved under a name.</summary>
/// <param name="pPage">The page on screen.</param>
/// <param name="pTarget">The file the user chose.</param>
/// <returns>For .svg, .png and .pdf the picture beside the page (graph.svg ...); for .html the page itself; '' when there is no
/// such file: a page that is not a chart (unit graph, explorer) has no picture.</returns>
function ChartFileFor(const pPage, pTarget: string): string;  // dl:ok unused-public-symbol@6d30 -- REVIEWED 2026-12-25 CONSOLE27: called by the tests, which this index does not hold

implementation

uses
  System.IOUtils,
  Vcl.Dialogs,
  Vcl.Forms,
  Winapi.Windows,
  DragLint.Plugin.OpenSourcePath,
  DragLint.Plugin.ReportText,  // dl:unit DragLint.Plugin.ReportText accepted -- REPORT_QUESTIONS is the one list of questions; the console shows the same
  DRagLint.CodeMap.Steps,
  DRagLint.Core.DirWalk,
  DRagLint.Console.Confirm,
  DRagLint.Console.Engine,
  DRagLint.Console.FormCheckData,
  DRagLint.Console.Model,
  DRagLint.Console.OpenAt,
  DRagLint.Console.Show,
  DRagLint.Console.Writes;

type
  TPageCommand = record
    Caption: string;
    { %s = output file or folder, then the database arguments, or the project alone for a page read from the files }
    Args: string;
    { the page below the output folder }
    Page: string;
    ToFolder: Boolean;
    { needs no index: the command takes --project and no --db }
    FromFiles: Boolean;
    { asks for the old and the new font }
    TwoFonts: Boolean;
  end;

const
  GAP = 6;
  BAR_STEP = 10000;
  BAR_H = 36;
  BTN_W = 84;
  EDIT_W = 260;
  SIZES_W = 110;
  COMBO_W = 340;
  ANSWER_H = 96;
  DROP_ROWS = 30;
  POLL_MS = 100;
  MS_PER_SECOND = 1000;
  PROJECT_TARGET = 'project';
  OUT_DIR = 'drag-lint-reports';
  PICTURE_BASE = 'graph';
  EXIT_STALE = 3;
  SITE_MARKER = '.drag-lint-site';
  FONT_REPLACE = 'font-replace';
  FLAG_SIZES = '--size-map';
  CHOSEN_FILE = 'font-replace-chosen.txt';
  FLAG_APPLY = '--apply';
  GROUP_NAMES: array[TReportTargetKind] of string = ('Routine', 'Field', 'Type', 'Unit', 'Project', 'Table');
  PAGES: array[0..11] of TPageCommand = (
    (Caption: 'Project: Unit graph (interactive)'; Args: 'graph --format html --interactive --output %s'; Page: 'unit-graph.html'; ToFolder: False; FromFiles: False),
    (Caption: 'Project: Project explorer'; Args: 'explorer --output %s'; Page: 'explorer.html'; ToFolder: False; FromFiles: False),
    (Caption: 'Project: Health report (folder map)'; Args: 'report --render %s'; Page: 'index.html'; ToFolder: True; FromFiles: False),
    (Caption: 'Project: Repair order (where to start)'; Args: 'metrics --repair-order --html --output %s'; Page: 'repair-order.html'; ToFolder: False; FromFiles: False),
    (Caption: 'Project: Reference site'; Args: 'site --output %s'; Page: 'index.html'; ToFolder: True; FromFiles: False),
    (Caption: 'Project: Fonts'; Args: 'font-report --html --output %s'; Page: 'fonts.html'; ToFolder: False; FromFiles: True),
    (Caption: 'Project: Components'; Args: 'component-report --html --output %s'; Page: 'components.html'; ToFolder: False; FromFiles: True),
    (Caption: 'Project: Program start'; Args: 'run-order start --html --output %s'; Page: 'program-start.html'; ToFolder: False; FromFiles: True),
    (Caption: 'Project: Program end'; Args: 'run-order end --html --output %s'; Page: 'program-end.html'; ToFolder: False; FromFiles: True),
    (Caption: 'Project: Replace a font'; Args: FONT_REPLACE + ' --html --output %s'; Page: 'font-replace.html'; ToFolder: False; FromFiles: True; TwoFonts: True),
    (Caption: 'Project: Code lists'; Args: 'code-list all --html --output %s'; Page: 'code-lists.html'; ToFolder: False; FromFiles: False),
    (Caption: 'Project: Maps'; Args: 'codemap list --html --output %s'; Page: 'codemaps.html'; ToFolder: False; FromFiles: False));

function ChartFileFor(const pPage, pTarget: string): string;
var
  Ext: string;
begin
  Ext := TPath.GetExtension(pTarget).ToLower;
  if (Ext = '.html') or (Ext = '.htm') then
    Result := pPage
  else if (Ext = '.svg') or (Ext = '.png') or (Ext = '.pdf') then
    Result := TPath.Combine(TPath.GetDirectoryName(pPage), PICTURE_BASE + Ext)
  else
    Result := '';
  if (Result <> '') and not TFile.Exists(Result) then
    Result := '';
end;

constructor TDLChartsTab.CreateIn(pParent: TWinControl);
begin
  inherited Create(pParent);
  Parent := pParent;
  Name := 'pnlCharts';
  BevelOuter := bvNone;
  Caption := '';
  FPageArgs := TDictionary<string, string>.Create;
  BuildControls;
  FillQuestions;
  FPoll := TTimer.Create(Self);
  FPoll.Interval := POLL_MS;
  FPoll.Enabled := False;
  FPoll.OnTimer := Poll;
  UpdateButtons;
end;

destructor TDLChartsTab.Destroy;
begin
  FreeAndNil(FRun);
  inherited; { frees the view, which may still report a page }  // dl:ok inherited-order@246d -- REVIEWED 2026-12-25 CONSOLE27: the view that inherited frees may still report a page, so the page list goes after it
  FreeAndNil(FPageArgs);
end;

function TDLChartsTab.AddBar(const pName: string): TPanel;
begin
  Result := TPanel.Create(Self);
  Result.Name := pName;
  Result.Caption := '';
  Result.BevelOuter := bvNone;
  Result.Height := ScaleValue(BAR_H);
  Result.Top := MaxInt div 2; { below the bars that exist }
  Result.Parent := Self;
  Result.Align := alTop;
end;

{ the controls of a bar stand in a row, in the order they are made }
procedure PlaceInBar(pControl: TControl; pBar: TWinControl; pWidth: Integer; pGap: Integer);
begin
  pControl.Left := (pBar.ControlCount + 1) * BAR_STEP; { behind the ones that stand there; nothing is aligned before the bar has a window }
  pControl.Width := pWidth;
  pControl.AlignWithMargins := True;
  pControl.Margins.SetBounds(pGap, pGap, 0, pGap);
  pControl.Parent := pBar;
  pControl.Align := alLeft;
end;

function TDLChartsTab.AddButton(const pName, pCaption: string; pParent: TWinControl; pClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(Self);
  Result.Name := pName;
  Result.Caption := pCaption;
  Result.OnClick := pClick;
  PlaceInBar(Result, pParent, ScaleValue(BTN_W), ScaleValue(GAP));
end;

function TDLChartsTab.AddLabel(const pCaption: string; pParent: TWinControl; pFocus: TWinControl): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Caption := pCaption;
  Result.FocusControl := pFocus;
  Result.Layout := tlCenter;
  PlaceInBar(Result, pParent, Result.Width, ScaleValue(GAP));
end;

procedure TDLChartsTab.BuildControls;
var
  Ask, Tools, Line: TPanel;
  Split: TSplitter;
begin
  Ask := AddBar('pnlChartAsk');
  FQuestion := TComboBox.Create(Self);
  FQuestion.Name := 'cboChartQuestion';
  FQuestion.Style := csDropDownList;
  FQuestion.DropDownCount := DROP_ROWS;
  FQuestion.OnChange := QuestionPicked;
  AddLabel('&Question', Ask, FQuestion);  // dl:ok function-result-ignored@810f -- REVIEWED 2026-12-25 CONSOLE27: the form owns the label
  PlaceInBar(FQuestion, Ask, ScaleValue(COMBO_W), ScaleValue(GAP));
  FTarget := TEdit.Create(Self);
  FTarget.Name := 'edtChartTarget';
  FTarget.Text := '';
  FTarget.OnKeyPress := TargetKey;
  FTargetLabel := AddLabel('&Target', Ask, FTarget);
  PlaceInBar(FTarget, Ask, ScaleValue(EDIT_W), ScaleValue(GAP));
  FTo := TEdit.Create(Self);
  FTo.Name := 'edtChartTo';
  FTo.Text := '';
  FTo.OnKeyPress := TargetKey;
  FToLabel := AddLabel('t&o', Ask, FTo);
  PlaceInBar(FTo, Ask, ScaleValue(EDIT_W), ScaleValue(GAP));
  FSizes := TEdit.Create(Self);
  FSizes.Name := 'edtChartSizes';
  FSizes.Text := '';
  FSizes.TextHint := '8=9,10=10';
  FSizes.Hint := 'Sizes that change too, in points: old=new, more than one with a comma. Empty: every size stays.';
  FSizes.ShowHint := True;
  FSizes.OnKeyPress := TargetKey;
  FSizesLabel := AddLabel('Si&zes', Ask, FSizes);
  PlaceInBar(FSizes, Ask, ScaleValue(SIZES_W), ScaleValue(GAP));

  Tools := AddBar('pnlChartTools');
  FShow := AddButton('btnChartShow', '&Show', Tools, ShowClick);
  FCancel := AddButton('btnChartCancel', '&Cancel', Tools, CancelClick);
  FBack := AddButton('btnChartBack', '< &Back', Tools, BackClick);
  FForward := AddButton('btnChartForward', '&Forward >', Tools, ForwardClick);
  FRefresh := AddButton('btnChartRefresh', '&Refresh', Tools, RefreshClick);
  FSave := AddButton('btnChartSave', 'Save &as...', Tools, SaveClick);
  FBrowser := AddButton('btnChartBrowser', 'Bro&wser', Tools, BrowserClick);
  FReindex := AddButton('btnChartReindex', 'Re&index', Tools, ReindexClick);

  Line := AddBar('pnlChartCommand');
  FCommand := TEdit.Create(Self);
  FCommand.Name := 'edtChartCommand';
  FCommand.Text := '';
  FCommand.ReadOnly := True;
  FCommand.AlignWithMargins := True;
  FCommand.Margins.SetBounds(ScaleValue(GAP), ScaleValue(GAP), ScaleValue(GAP), ScaleValue(GAP));
  FCommand.Parent := Line;
  FCommand.Align := alClient;

  FAnswer := TMemo.Create(Self);
  FAnswer.Name := 'memChartAnswer';
  FAnswer.Parent := Self;
  FAnswer.Lines.Clear;
  FAnswer.Align := alBottom;
  FAnswer.Height := ScaleValue(ANSWER_H);
  FAnswer.ReadOnly := True;
  FAnswer.WordWrap := False;
  FAnswer.ScrollBars := ssBoth;
  Split := TSplitter.Create(Self);
  Split.Name := 'splChart';
  Split.Parent := Self;
  Split.Align := alBottom;
  Split.Top := FAnswer.Top - 1;

  FView := TChartView.Create(Self);
  FView.Name := 'pnlChartView';
  FView.Parent := Self;
  FView.Align := alClient;
  FView.Status := 'Pick a question, name its target and press Show.';
  FView.OnFindHost := FindViewHost;
  FView.OnBrowse := OpenPage;
  FView.OnOpenSource := OpenSource;
  FView.OnRecentre := Recentre;
  FView.OnReplaceFonts := ReplaceFonts;
  FView.OnChooseFont := ChooseFont;
  FView.OnCodeMap := CodeMapClick;
  FView.OnPageChange := PageChanged;
  FView.OnLog := LogView;
end;

{ The controls show the question that a command line from outside asks, so that the user can change it and go on. }
procedure TDLChartsTab.SelectQuestion(const pArgs: string);
var
  I: Integer;
  Index: NativeInt;
begin
  for I := 0 to FQuestion.Items.Count - 1 do
  begin
    Index := NativeInt(FQuestion.Items.Objects[I]);
    if (Index >= 0) and SameText(REPORT_QUESTIONS[Index].Id, AskQuestionOf(pArgs)) then
    begin
      FQuestion.ItemIndex := I;
      QuestionPicked(FQuestion);
      FTarget.Text := if FTarget.Enabled then FlagValue(pArgs, '--target') else '';
      FTo.Text := FlagValue(pArgs, '--to');
      Exit;
    end;
  end;
end;

procedure TDLChartsTab.FillQuestions;
var
  Kind: TReportTargetKind;
  I: Integer;
begin
  { Objects holds the index in REPORT_QUESTIONS; a page is stored below zero }
  FQuestion.Items.BeginUpdate;
  try
    for Kind := Low(TReportTargetKind) to High(TReportTargetKind) do
      for I := Low(REPORT_QUESTIONS) to High(REPORT_QUESTIONS) do
        if REPORT_QUESTIONS[I].Kind = Kind then
          FQuestion.Items.AddObject(GROUP_NAMES[Kind] + ': ' + REPORT_QUESTIONS[I].Caption.TrimRight(['.']), TObject(NativeInt(I)));
    for I := Low(PAGES) to High(PAGES) do
      FQuestion.Items.AddObject(PAGES[I].Caption, TObject(NativeInt(-1 - I)));
  finally
    FQuestion.Items.EndUpdate;
  end;
  FQuestion.ItemIndex := 0;
  QuestionPicked(FQuestion);
end;

{ the index in PAGES of the picked line; -1 = it is a question }
function TDLChartsTab.PickedPage: Integer;
begin
  Result := -1 - Integer(NativeInt(FQuestion.Items.Objects[FQuestion.ItemIndex]));
  if Result < 0 then
    Result := -1;
end;

procedure TDLChartsTab.QuestionPicked(pSender: TObject);
var
  Index: NativeInt;
  TwoFonts, NeedsTo: Boolean;
begin
  Index := NativeInt(FQuestion.Items.Objects[FQuestion.ItemIndex]);
  TwoFonts := (PickedPage >= 0) and PAGES[PickedPage].TwoFonts;
  FTarget.Enabled := TwoFonts or (Index >= 0) and (REPORT_QUESTIONS[Index].Kind <> rtkProject);
  FTargetLabel.Caption := if TwoFonts then '&Font' else '&Target';
  NeedsTo := TwoFonts or (Index >= 0) and QuestionTakesSecondRoutine(REPORT_QUESTIONS[Index].Id);
  FTo.Visible := NeedsTo;
  FToLabel.Visible := NeedsTo;
  FSizes.Visible := TwoFonts;
  FSizesLabel.Visible := TwoFonts;
end;

procedure TDLChartsTab.TargetKey(pSender: TObject; var pKey: Char);
begin
  if pKey <> #13 then
    Exit;
  pKey := #0;
  if FShow.Enabled then
    ShowClick(FShow);
end;

procedure TDLChartsTab.Configure(const pEngine, pProject, pDb: string);
begin
  FEngine := pEngine;
  FProject := Trim(pProject);
  FDb := Trim(pDb);
  UpdateButtons;
end;

procedure TDLChartsTab.Status(const pText: string);
begin
  if Assigned(FOnStatus) then
    FOnStatus(pText);
end;

procedure TDLChartsTab.UpdateButtons;
var
  Idle: Boolean;
begin
  Idle := FRun = nil;  // dl:ok replace-temp-with-query@495a -- REVIEWED 2026-12-25 CONSOLE27: a named local reads better than four comparisons
  FShow.Enabled := Idle and (FEngine <> '');
  FCancel.Enabled := not Idle;
  FBack.Enabled := FView.ShownPage <> '';
  FForward.Enabled := FView.ShownPage <> '';
  FRefresh.Enabled := Idle and ((FRetryArgs <> '') or (ShownArgs <> ''));
  FReindex.Visible := FReindexArgs <> '';
  FReindex.Enabled := Idle;
  FSave.Enabled := ShownPage <> '';
  FBrowser.Enabled := ShownPage <> '';
end;

function TDLChartsTab.ShownPage: string;
begin
  Result := if FView.ShownPage <> '' then FView.ShownPage else FLastPage;
end;

{ The command that drew the page on screen. The tabs hold several charts, so the last command is not always the right one. }
function TDLChartsTab.ShownArgs: string;
begin
  if not FPageArgs.TryGetValue(ShownPage.ToLower, Result) then
    Result := '';
end;

procedure TDLChartsTab.PageChanged(pSender: TObject);
begin
  UpdateButtons;
end;

function TDLChartsTab.FindViewHost: string;
var
  Folder: string;
begin
  if FViewHostHint <> '' then
    Exit(if TFile.Exists(FViewHostHint) then FViewHostHint else '');
  for Folder in [TPath.GetDirectoryName(ParamStr(0)), TPath.GetDirectoryName(FEngine)] do
  begin
    Result := TPath.Combine(Folder, VIEW_HOST_EXE);
    if TFile.Exists(Result) then
      Exit;
  end;
  Result := '';
end;

function TDLChartsTab.IndexArgs(pWithProject: Boolean): string;
begin
  Result := '';
  if FDb <> '' then
    Result := ' --db ' + QuoteArg(FDb);
  if (FProject <> '') and (pWithProject or (FDb = '')) then
    Result := Result + ' --project ' + QuoteArg(FProject);
end;

procedure TDLChartsTab.ShowProjectPage(pPage: Integer);
var
  Page: TPageCommand;
  Folder, Output, Fonts: string;
begin
  Page := PAGES[pPage];
  Fonts := '';
  if Page.FromFiles and (FProject = '') then
  begin
    Status('open a project first: this page is read from its files, not from the index');
    Exit;
  end;
  if (FDb = '') and not Page.FromFiles and Page.Args.StartsWith('metrics ') then
  begin
    Status('index the project first: this page is read from its index'); { metrics takes no --project }
    Exit;
  end;
  if Page.TwoFonts then
  begin
    if not IsValidReportTarget(Trim(FTarget.Text)) or not IsValidReportTarget(Trim(FTo.Text)) then
    begin
      Status('name the font to replace and the new font (no double quote)');
      Exit;
    end;
    Fonts := ' --from ' + QuoteArg(Trim(FTarget.Text)) + ' --to ' + QuoteArg(Trim(FTo.Text));
    if Trim(FSizes.Text) <> '' then
    begin
      if not IsValidReportTarget(Trim(FSizes.Text)) then
      begin
        Status('write the sizes as old=new, for example 8=9,10=10');
        Exit;
      end;
      Fonts := Fonts + ' ' + FLAG_SIZES + ' ' + QuoteArg(Trim(FSizes.Text)); { the engine checks them and says what is wrong }
    end;
  end;
  { a folder per database: the pages of two projects do not overwrite each other }
  Folder := TPath.Combine(TPath.Combine(TPath.GetTempPath, OUT_DIR),
    'console-' + TPath.GetFileNameWithoutExtension(if FDb <> '' then FDb else FProject));
  if Page.ToFolder then
    Folder := TPath.Combine(Folder, SplitArgs(Page.Args)[0]);
  CreateFolderIfMissing(if Page.ToFolder then TPath.GetDirectoryName(Folder) else Folder);
  Output := if Page.ToFolder then Folder else TPath.Combine(Folder, Page.Page);
  Start(Format(Page.Args, [QuoteArg(Output)]) + Fonts + (if Page.FromFiles then ' --project ' + QuoteArg(FProject) else IndexArgs(False)),
    TPath.Combine(Folder, Page.Page), ctmNew);
end;

procedure TDLChartsTab.ShowClick(pSender: TObject);
var
  Index: NativeInt;
  Target, Args: string;
  Question: TReportQuestion;
begin
  if (FRun <> nil) or (FQuestion.ItemIndex < 0) then
    Exit;
  if (FProject = '') and (FDb = '') then
  begin
    Status('open a project first: the chart is drawn from its index');
    Exit;
  end;
  Index := NativeInt(FQuestion.Items.Objects[FQuestion.ItemIndex]);
  if Index < 0 then
  begin
    ShowProjectPage(-1 - Index);
    Exit;
  end;
  Question := REPORT_QUESTIONS[Index];
  Target := if Question.Kind = rtkProject then PROJECT_TARGET else Trim(FTarget.Text);
  if not IsValidReportTarget(Target) then
  begin
    Status('name the target: ' + Question.Caption.TrimRight(['.']) + ' (no double quote)');
    Exit;
  end;
  Args := 'ask ' + Question.Id + ' --target ' + QuoteArg(Target);
  if QuestionTakesSecondRoutine(Question.Id) then
  begin
    if not IsValidReportTarget(Trim(FTo.Text)) then
    begin
      Status('name the second routine (no double quote)');
      Exit;
    end;
    Args := Args + ' --to ' + QuoteArg(Trim(FTo.Text));
  end;
  Start(Args + IndexArgs(True) + ' --plain', '', ctmNew);
end;

function TDLChartsTab.RunAsk(const pArgs: string): Boolean;
begin
  Result := (FRun = nil) and (FEngine <> '');
  if Result then
  begin
    SelectQuestion(pArgs);
    Start(pArgs, '', ctmNew);
  end
  else
    Status(if FEngine = '' then 'no engine found' else 'a chart is still being drawn; try again when it is there');
end;

function TDLChartsTab.RunPage(const pArgs: string): Boolean;
var
  Owner, Folder: string;
begin
  Result := (FRun = nil) and (FEngine <> '');
  if not Result then
  begin
    Status(if FEngine = '' then 'no engine found' else 'a chart is still being drawn; try again when it is there');
    Exit;
  end;
  Owner := FlagValue(pArgs, '--db');
  if Owner = '' then
    Owner := FlagValue(pArgs, '--project');
  Folder := TPath.Combine(TPath.Combine(TPath.GetTempPath, OUT_DIR), 'console-' + TPath.GetFileNameWithoutExtension(Owner));
  Folder := TPath.Combine(Folder, SplitArgs(pArgs)[0]);
  CreateFolderIfMissing(TPath.GetDirectoryName(Folder));
  Start(pArgs + ' --output ' + QuoteArg(Folder), TPath.Combine(Folder, 'index.html'), ctmNew);
end;

procedure TDLChartsTab.Start(const pArgs, pPage: string; pMode: TChartTabMode);
var
  Notice: string;
begin
  FCommand.Text := 'drag-lint ' + pArgs;
  Notice := HoldNotice;
  if Notice <> '' then
  begin
    Status(Notice);
    Exit;
  end;
  FRunArgs := pArgs;
  FRunPage := pPage;
  FRunMode := pMode;
  FRunText := '';
  if not FReindexing then
    FReindexArgs := '';
  FRun := TDLEngineRun.Create(FEngine, pArgs);
  FPoll.Enabled := True;
  UpdateButtons;
end;

procedure TDLChartsTab.Poll(pSender: TObject);
var
  Done, Cancelled: Boolean;
  ExitCode: Integer;
  Seconds: string;
begin
  if FRun = nil then
    Exit;
  Done := FRun.Finished;
  FRunText := FRunText + FRun.Drain;
  Seconds := Format('%.1f s', [FRun.ElapsedMs / MS_PER_SECOND], TFormatSettings.Invariant);
  if not Done then
  begin
    Status((if FReindexing then 'reindexing, ' else 'drawing, ') + Seconds);
    Exit;
  end;
  FPoll.Enabled := False;
  ExitCode := FRun.ExitCode;
  FRunExit := ExitCode;
  Cancelled := FRun.Cancelled;
  FreeAndNil(FRun);
  Finished(ExitCode, Cancelled);
  UpdateButtons;
end;

function HasWriteFlag(const pArgs: string): Boolean;
begin
  Result := WriteReason(pArgs) <> '';
end;

procedure TDLChartsTab.Finished(pExit: Integer; pCancelled: Boolean);  // dl:ok boolean-flag-parameter@c64e -- REVIEWED 2026-12-25 CONSOLE27: how the run ended is data, not a mode
var
  WasReindex: Boolean;
  Commands: TArray<TReindexCommand>;
begin
  WasReindex := FReindexing;
  FReindexing := False;
  if pCancelled then
  begin
    Status('cancelled');
    Exit;
  end;
  if WasReindex then
  begin
    FAnswer.Text := FRunText;
    if pExit <> 0 then
      Status(Format('the reindex ended with exit %d', [pExit]))
    else
    begin
      FReindexArgs := '';
      RefreshClick(FRefresh);
    end;
    Exit;
  end;
  FAnswer.Text := FRunText;
  { a question that failed is what Refresh asks again; a command that writes is never repeated without asking }
  FRetryArgs := if (pExit = 0) or HasWriteFlag(FRunArgs) then '' else FRunArgs;
  FRetryPage := FRunPage;
  FRetryMode := FRunMode;
  if (pExit = 0) and HasWriteFlag(FRunArgs) then
  begin
    Status('replaced; the files and their backups are listed below; press Refresh for the places that are left');
    Exit;
  end;
  if (pExit = 0) or (pExit = CODE_MAP_REFUSED) and IsCodeMapPage(SplitArgs(FRunArgs)) then
  begin
    FRetryArgs := ''; { a refused step has its page, which says why }
    AnswerArrived;
    Exit;
  end;
  if (pExit = FILES_NOT_READ) and FRunText.Contains(NOT_READ_MARK) and (FRunPage <> '') and FRunText.Contains('-> ' + FRunPage) then
  begin
    { the engine wrote the page and names the files it could not read }
    AnswerArrived;
    Status('shown: ' + FLastPage + '; not every file was read, see the text below the chart');
    Exit;
  end;
  if pExit = EXIT_STALE then
  begin
    { only the reindex of one project is offered: it is the console's daily command }
    Commands := ParseReindexCommands(FRunText);
    if (Length(Commands) = 1) and (Commands[0].Kind = rikProject) then
      FReindexArgs := 'index --project ' + QuoteArg(Commands[0].ProjectFile) + ' --db ' + QuoteArg(Commands[0].Db);
    Status('the index is older than the source; ' + if FReindexArgs <> '' then 'press Reindex, or run the command shown below the chart'
      else 'index the project again (see the text below the chart), then ask again');
  end
  else
    Status(Format('exit %d: %s', [pExit, AskReportReason(FRunText).Split([#13, #10])[0]]));
end;

procedure TDLChartsTab.AnswerArrived;
var
  Bundle, Question, Title: string;
begin
  Question := AskQuestionOf(FRunArgs);
  Bundle := if FRunPage <> '' then FRunPage else ParseAskBundleDir(FRunText);
  if (Bundle = '') or not TFile.Exists(BundleIndexHtml(Bundle)) then
  begin
    Status('answered; this answer has no chart, its text is below');
    Exit;
  end;
  FLastPage := BundleIndexHtml(Bundle);
  FPageArgs.AddOrSetValue(FLastPage.ToLower, FRunArgs);
  Title := if Question <> '' then Question + ' ' + FlagValue(FRunArgs, '--target') else SplitArgs(FRunArgs)[0];
  if IsCodeMapPage(SplitArgs(FRunArgs)) then
  begin
    { Refresh draws the map again; it must not repeat the step }
    FPageArgs[FLastPage.ToLower] := JoinArgs(CodeMapShown(SplitArgs(FRunArgs), FRunExit) + ['--output', FLastPage]);
    Title := CodeMapPageTitle(SplitArgs(FRunArgs));
  end;
  FView.ShowBundle(Bundle, Title, FRunMode);
  Status('shown: ' + FLastPage);
end;

procedure TDLChartsTab.ShowPage(const pPage, pTitle: string);
begin
  FLastPage := pPage;
  FView.ShowBundle(pPage, pTitle, ctmNew);
  UpdateButtons;
end;

{ A recentre clicked in the page. Both values come from another process: the question must be in the list and the target must
  be usable, as in the plugin. The other flags of the last question (database, depth) stay. }
procedure TDLChartsTab.Recentre(const pQuestion, pTarget: string);
var
  Question: TReportQuestion;
  Base: string;
begin
  if (FRun <> nil) or not FindReportQuestion(pQuestion, Question) or QuestionTakesSecondRoutine(Question.Id)
    or not IsValidReportTarget(pTarget) then
  begin
    Status('this chart cannot be recentred there');
    Exit;
  end;
  Base := if SameText(AskQuestionOf(ShownArgs), Question.Id) then ShownArgs
    else 'ask ' + Question.Id + IndexArgs(True) + ' --plain';
  FTarget.Text := pTarget;
  Start(WithFlag(Base, '--target', pTarget), '', ctmCurrent);
end;

{ "Replace selected" in a font-replace page. The page comes from another process, so it only says which places; the project and the
  fonts are those of the command that drew the page. The engine refuses ids of another plan and a file that changed since. }
procedure TDLChartsTab.ReplaceFonts(const pPlan: string; const pIds: TArray<string>);
var
  Drawn, Args, ChosenFile: string;
  Always: Boolean;
begin
  Drawn := ShownArgs;
  if (FRun <> nil) or not Drawn.StartsWith(FONT_REPLACE + ' ') then
  begin
    Status('these places cannot be replaced now: draw the page with Project: Replace a font');
    Exit;
  end;
  ChosenFile := TPath.Combine(TPath.GetDirectoryName(ShownPage), CHOSEN_FILE);
  Args := FONT_REPLACE;
  for var Flag in ['--from', '--to', '--project'] do
    Args := Args + ' ' + Flag + ' ' + QuoteArg(FlagValue(Drawn, Flag));
  if FlagValue(Drawn, FLAG_SIZES) <> '' then
    Args := Args + ' ' + FLAG_SIZES + ' ' + QuoteArg(FlagValue(Drawn, FLAG_SIZES));
  Args := Args + ' --select ' + QuoteArg(ChosenFile) + ' ' + FLAG_APPLY;
  if not ConfirmWrite(Self, 'drag-lint ' + Args, Format('replaces the font at %d place(s); each changed file gets a backup beside it', [Length(pIds)]), Always, False) then
  begin
    Status('not run: you cancelled the replacement');
    Exit;
  end;
  try
    TFile.WriteAllBytes(ChosenFile, TEncoding.UTF8.GetBytes('# plan ' + pPlan + sLineBreak + string.Join(sLineBreak, pIds) + sLineBreak));
  except
    on E: Exception do  { disk full, no right: nothing ran, the window goes on }
    begin
      Status('nothing replaced, the selection could not be written: ' + E.Message);
      Exit;
    end;
  end;
  Start(Args, '', ctmCurrent);
end;

{ "Replace this font..." in a font-report page: the page to replace it, with the font filled in; the user names the new one. }
procedure TDLChartsTab.ChooseFont(const pFont: string);
var
  I: Integer;
begin
  for I := 0 to FQuestion.Items.Count - 1 do
  begin
    FQuestion.ItemIndex := I;
    if (PickedPage < 0) or not PAGES[PickedPage].TwoFonts then
      Continue;
    QuestionPicked(FQuestion);
    FTarget.Text := pFont;
    FTo.Text := '';
    if FTo.CanFocus then
      FTo.SetFocus;
    Status('name the new font under "to" and press Show; nothing is written yet');
    Exit;
  end;
end;

{ A click in a page about code maps. The index and the map are those of the command that drew the page. }
procedure TDLChartsTab.CodeMapClick(const pEvent: TChartEvent);
var
  Args: TArray<string>;
  Page: string;
begin
  Args := CodeMapCommand(SplitArgs(ShownArgs), TCodeMapClick.Create(pEvent.Map, pEvent.Step, pEvent.Node, pEvent.Text));
  if (FRun <> nil) or (Args = nil) then
  begin
    Status(if FRun <> nil then 'the last click is still being worked on' else 'this page is out of date: press Refresh, then try again');
    Exit;
  end;
  Page := TPath.Combine(TPath.GetDirectoryName(ShownPage), CodeMapPageFile(Args));
  Start(JoinArgs(Args + ['--output', Page]), Page, ctmCurrent);
end;

procedure TDLChartsTab.OpenSource(const pFile: string; pLine: Integer);
var
  Why: string;
begin
  if not IsOpenableSourcePath(pFile, Why) then
  begin
    Status('not opened, ' + Why + ': ' + pFile);
    Exit;
  end;
  OpenAt(pFile, pLine);
  Status('opened ' + pFile + ':' + pLine.ToString);
end;

procedure TDLChartsTab.CancelClick(pSender: TObject);
begin
  if FRun <> nil then
    FRun.Cancel;
end;

procedure TDLChartsTab.BackClick(pSender: TObject);
begin
  FView.GoBack;
end;

procedure TDLChartsTab.ForwardClick(pSender: TObject);
begin
  FView.GoForward;
end;

procedure TDLChartsTab.RefreshClick(pSender: TObject);
begin
  if FRun <> nil then
    Exit;
  if FRetryArgs <> '' then
    Start(FRetryArgs, FRetryPage, FRetryMode)
  else if ShownArgs <> '' then
    Start(ShownArgs, if AskQuestionOf(ShownArgs) <> '' then '' else ShownPage, ctmCurrent);
end;

procedure TDLChartsTab.RefreshShown;
begin
  if FRefresh.Enabled then
    RefreshClick(FRefresh);
end;

procedure TDLChartsTab.ReindexClick(pSender: TObject);
begin
  if (FRun <> nil) or (FReindexArgs = '') then
    Exit;
  FReindexing := True;
  Start(FReindexArgs, '', ctmCurrent);
  FReindexing := FRun <> nil; { a maintenance hold starts nothing }
end;

procedure TDLChartsTab.SaveClick(pSender: TObject);
var
  Target, Source: string;
  Dialog: TSaveDialog;
begin
  Target := FSaveTarget;
  if Target = '' then
  begin
    Dialog := TSaveDialog.Create(nil);
    try
      Dialog.DefaultExt := 'svg';
      Dialog.Filter := 'SVG picture (*.svg)|*.svg|PNG picture (*.png)|*.png|PDF (*.pdf)|*.pdf|Web page (*.html)|*.html';
      Dialog.Options := Dialog.Options + [ofOverwritePrompt];
      if not Dialog.Execute(Handle) then
        Exit;
      Target := Dialog.FileName;
    finally
      Dialog.Free;
    end;
  end;
  if TFile.Exists(TPath.Combine(TPath.GetDirectoryName(ShownPage), SITE_MARKER)) then
  begin
    Status('a site is a folder of pages, copy the folder: ' + TPath.GetDirectoryName(ShownPage));
    Exit;
  end;
  Source := ChartFileFor(ShownPage, Target);
  if Source = '' then
  begin
    Status('this page has no picture of that kind; save it as .html');
    Exit;
  end;
  try
    TFile.Copy(Source, Target, True);
    Status('chart saved to ' + Target);
  except
    on E: Exception do  { disk full, no right, bad path: the window says so and goes on }
      Status('chart not saved: ' + E.Message);
  end;
end;

procedure TDLChartsTab.BrowserClick(pSender: TObject);
begin
  OpenPage(ShownPage);
end;

end.
