unit DragLint.Plugin.Reports;

{ The drag-lint > Reports submenu: every question of `drag-lint ask` (the engine's
  twin of charts\src\Ask-Report.ps1), asked from inside RAD Studio.

  WHAT A CLICK DOES.
    1. Picks the target. Caret questions (routine / field / type) save first
       if the active unit is modified -- otherwise the caret line need not
       match the index -- then ask `drag-lint typeat --format json` for the
       resolved qualified name, falling back to the bare identifier. A control
       question (feeds-from, lands-where, round-trip) rewrites
       Unit.TForm.Control to <FormInstance>.<Control> from the unit's DFM,
       because feeds-from and lands-where refuse the typeat form. Project
       questions send 'project'; table questions prompt for a name. Every
       target except 'project' is shown in an editable prompt first.
    2. Runs `drag-lint ask ... --plain --open` off the main thread with a progress
       window -- marquee, elapsed seconds, Cancel (1.52 REPPROG). Cancel kills
       this run's child only and shows nothing. While it runs, the report's DB is
       held on the job queue, so no reindex or lint-all on it starts under the
       report. Charts open in the drag-lint Chart panel (1.60, DragLint.Plugin.ChartFrame) when
       drag-lint-view.exe is installed, else in the browser (--open). No pwsh and no Ask-Report.ps1
       are looked for here: the engine answers every question in-process (all 26
       since the CHARTS port).
    3. On exit 0 the text answer becomes a DocInsight block
       (DragLint.Plugin.ReportText), shown in a small
       modeless window with a Copy button (1.70: nothing is copied until the click). Exit 1 and 2 show the verb's
       reason; exit 3 (stale index) shows the reindex command and offers to run
       it as the incremental index job -- never a folder target, never a
       --rebuild.

  Everything that decides what is sent and what is shown lives in
  DragLint.Plugin.ReportText, which has no ToolsAPI and is unit-tested. }

interface

uses
  Vcl.Menus;

type
  /// <summary>Adds one clickable menu item wired to InvokeReportQuestionAt.</summary>
  /// <param name="pParent">The submenu to add to.</param>
  /// <param name="pCaption">The item caption.</param>
  /// <param name="pQuestionIndex">The REPORT_QUESTIONS index the click must ask;
  /// the host binds it to the click handler (InvokeReportQuestionAt).</param>
  /// <returns>The new item. Its Tag also carries the index, for diagnostics only.</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.Reports.pas), DragLint.Plugin.Reports.BuildReportsMenu (DragLint.Plugin.Reports.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReportsAddItem = reference to function(pParent: TMenuItem; const pCaption: string;
    pQuestionIndex: Integer): TMenuItem;

  /// <summary>Adds a separator line to a submenu.</summary>
  /// <param name="pParent">The submenu to add to.</param>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.Reports.pas), DragLint.Plugin.Reports.BuildReportsMenu (DragLint.Plugin.Reports.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReportsAddSeparator = reference to procedure(pParent: TMenuItem);

  /// <summary>Adds a disabled section header to a submenu.</summary>
  /// <param name="pParent">The submenu to add to.</param>
  /// <param name="pCaption">The header text.</param>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.Reports.pas), DragLint.Plugin.Reports.BuildReportsMenu (DragLint.Plugin.Reports.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReportsAddHeader = reference to procedure(pParent: TMenuItem; const pCaption: string);

/// <summary>Fills the Reports submenu: one section header per selection kind,
/// then that kind's questions, in catalog order.</summary>
/// <param name="pParent">The (empty) Reports submenu.</param>
/// <param name="pAddItem">The host's item factory; it must bind the item's
/// click to InvokeReportQuestionAt with the index it is given. Ownership of items and click wrappers stays
/// with the host's existing menu teardown.</param>
/// <param name="pAddSeparator">The host's separator factory.</param>
/// <param name="pAddHeader">The host's section-header factory.</param>
/// <remarks>
/// Main thread only. The host passes factories rather than this unit
/// creating items itself so every drag-lint menu item keeps ONE owner and ONE
/// teardown path (Editor's GMenuItems / GWrappers).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.RegisterDragLintMenu (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: DragLint.Plugin.ReportText.ReportGroupCaption, pAddHeader, pAddItem, pAddSeparator</para>
/// <seealso cref="DragLint.Plugin.ReportText.ReportGroupCaption"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure BuildReportsMenu(pParent: TMenuItem; const pAddItem: TReportsAddItem;
  const pAddSeparator: TReportsAddSeparator; const pAddHeader: TReportsAddHeader);

/// <summary>Click handler for every Reports item: asks question pIndex of REPORT_QUESTIONS.</summary>
/// <param name="Sender">Whatever the IDE passes as the click's sender; logged, never relied on.</param>
/// <param name="pIndex">The question index bound to the item when the menu was built.</param>
/// <remarks>
/// Main thread only. Returns as soon as the run is started; a progress window
/// with Cancel shows meanwhile and the answer arrives later on the main thread.
/// Every click writes a 'Reports: click' line to the plugin log first, and every
/// way it can stop before the run is started writes a 'Reports:' line too; where
/// the user acted, it also shows why (1.51.2 RPT: it used to read the index from
/// TMenuItem(Sender).Tag and return silently).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.RegisterDragLintMenu (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: DragLint.Plugin.ChartFrame.ChartPanelAvailable, DragLint.Plugin.LspClient.DebugLog, DragLint.Plugin.Reports.ChooseTargetThen, DragLint.Plugin.Reports.PromptSecondRoutine, DragLint.Plugin.Reports.ResolveRunTools, DragLint.Plugin.Reports.StartReport, DragLint.Plugin.ReportText.BuildAskCmdLine, DragLint.Plugin.ReportText.QuestionTakesSecondRoutine, DragLint.Plugin.ReportText.ReportClickQuestion, DragLint.Plugin.ThemeHook.IdeShowMessage, Format</para>
/// <seealso cref="DragLint.Plugin.ChartFrame.ChartPanelAvailable"/>
/// <seealso cref="DragLint.Plugin.LspClient.DebugLog"/>
/// <seealso cref="DragLint.Plugin.Reports.ChooseTargetThen"/>
/// <seealso cref="DragLint.Plugin.Reports.PromptSecondRoutine"/>
/// <seealso cref="DragLint.Plugin.Reports.ResolveRunTools"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure InvokeReportQuestionAt(Sender: TObject; pIndex: Integer);

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  System.SysUtils
  , System.Classes
  , System.Generics.Collections
  , System.UITypes
  , Vcl.Forms
  , Vcl.Controls
  , Vcl.StdCtrls
  , Vcl.ExtCtrls
  , Vcl.Dialogs
  , Vcl.Clipbrd
  , ToolsAPI
  , DragLint.Plugin.AiDescribeModel
  , DragLint.Plugin.AiDescribeIde
  , DragLint.Plugin.ReportText  // dl:unit DragLint.Plugin.ReportText accepted -- REPORT_QUESTIONS is the catalog this unit builds the menu from; it travels with the unit by design
  , DragLint.Plugin.JobQueue
  , DragLint.Plugin.IndexJob  // dl:unit DragLint.Plugin.IndexJob accepted -- a section reindex shares the save-time reindex ceiling INDEX_JOB_TIMEOUT_MS on purpose
  , DragLint.Plugin.CliAsync
  , DragLint.Plugin.ReportProgress
  , DragLint.Plugin.ExeResolver
  , DragLint.Plugin.Theme
  , DragLint.Plugin.LspClient
  , DragLint.Plugin.Editor
  , DragLint.Plugin.ChartHost
  , DragLint.Plugin.ChartFrame
  , DRagLint.Index.Manifest { TProjectDbMatch }
  , DragLint.Plugin.DbResolver
  , DragLint.Plugin.LiveMetrics { the routine around the caret, for a routine question's target box }
  , DragLint.Plugin.ThemeHook
  , DragLint.Plugin.Dialogs { IdePickFromList }
  ;

const
  MSG_PREFIX = 'drag-lint Reports: ';
  { drag-lint ask's documented exit codes (Ask-Report.ps1's) }
  ASK_EXIT_ANSWERED = 0;
  ASK_EXIT_REFUSED = 1;
  ASK_EXIT_SETUP = 2;
  ASK_EXIT_STALE = 3;
  { A round-trip measured ~55-60 s on ORM3. A STALL budget (ProcRun): the child is
    killed only after this long with neither output nor CPU. }
  REPORT_TIMEOUT_MS = 600000;
  TYPEAT_TIMEOUT_MS = 20000;
  PROJECT_TARGET = 'project';
  { the report window }
  WIN_WIDTH = 820;
  WIN_HEIGHT = 460;
  BAR_HEIGHT = 38;
  BTN_WIDTH = 90;
  WIDE_BTN_WIDTH = 110;
  BTN_GAP = 6;
  DEFAULT_FONT_NAME = 'Consolas';
  DEFAULT_FONT_SIZE = 9;
  AI_PANEL_HEIGHT = 150;

type
  { A small modeless window: the DocInsight block in a read-only memo, with
    Copy and Close. Frees itself on close; any number may be open. }
  TDragLintReportTextForm = class(TForm)
  private
    FMemo: TMemo;
    FBundle: string;
    FAiPanel: TPanel;
    FAiLabel: TLabel;
    FAiMemo: TMemo;
    FBtnDescribe: TButton;
    FBtnCopyAi: TButton;
    procedure HandleCopy(Sender: TObject);
    procedure HandleCopyAi(Sender: TObject);
    procedure HandleDescribe(Sender: TObject);
    procedure HandleDescribeDone(pExit: Integer; const pOutput: string);
    procedure HandleClose(Sender: TObject);
  protected
    procedure DoClose(var Action: TCloseAction); override;
  public
    constructor CreateReport(AOwner: TComponent; const ACaption, AText: string; const ABundle: string = '');
    destructor Destroy; override;
  end;

var
  { Every report text window still open: they have no owner (an Application-owned form would outlive
    this package's code), so finalization frees them. Destroy removes each one. }
  GReportTexts: TList<TDragLintReportTextForm> = nil;

constructor TDragLintReportTextForm.CreateReport(AOwner: TComponent; const ACaption, AText: string; const ABundle: string);
var
  Bar     : TPanel;

  function AddButton(const pCaption: string; pClick: TNotifyEvent): TButton;
  begin
    Result:= TButton.Create(Self);
    Result.Parent:= Bar;
    Result.Caption:= pCaption;
    Result.Width:= ScaleValue(BTN_WIDTH);
    Result.Align:= alRight;
    Result.AlignWithMargins:= True;
    var Gap: Integer:= ScaleValue(BTN_GAP);
    Result.Margins.SetBounds(Gap, Gap, Gap, Gap);
    Result.OnClick:= pClick;
  end;

begin
  inherited CreateScaledNew(AOwner);
  ThemeUiFont(Font, CurrentPPI);
  if GReportTexts <> nil then GReportTexts.Add(Self);
  Caption:= ACaption;
  BorderStyle:= bsSizeToolWin;
  Position:= poScreenCenter;
  ClientWidth:= ScaleValue(WIN_WIDTH);
  ClientHeight:= ScaleValue(WIN_HEIGHT);

  Bar:= TPanel.Create(Self);
  Bar.Parent:= Self;
  Bar.Align:= alBottom;
  Bar.Height:= ScaleValue(BAR_HEIGHT);
  Bar.BevelOuter:= bvNone;
  { alRight stacks right-to-left in creation order: Close ends up rightmost }
  AddButton('Close', HandleClose).Cancel:= True;
  AddButton('Copy', HandleCopy).Default:= True;
  FBundle:= ABundle;
  { Describe (AI)... shows only when the page enabled it, no kill switch is set, and the answer has a chart bundle }
  FBtnCopyAi:= AddButton('Copy AI text', HandleCopyAi);
  FBtnCopyAi.Width:= ScaleValue(WIDE_BTN_WIDTH);
  FBtnCopyAi.Visible:= False;
  FBtnDescribe:= AddButton(AI_DESCRIBE_BUTTON_CAPTION, HandleDescribe);
  FBtnDescribe.Width:= ScaleValue(WIDE_BTN_WIDTH);
  FBtnDescribe.Visible:= AiDescribeButtonVisible(LoadAiPageSettings(AiSettingsFilePath(GetEnvironmentVariable('APPDATA'))),
    AiDescribePolicyOff(GetEnvironmentVariable(AI_PAGE_KILL_SWITCH_ENV)), FBundle);
  if FBundle <> '' then RememberLastBundle(FBundle);
  FAiPanel:= TPanel.Create(Self);
  FAiPanel.Parent:= Self;
  FAiPanel.Align:= alBottom;
  FAiPanel.Height:= ScaleValue(AI_PANEL_HEIGHT);
  FAiPanel.BevelOuter:= bvNone;
  FAiPanel.Visible:= False;
  FAiLabel:= TLabel.Create(Self);
  FAiLabel.Parent:= FAiPanel;
  FAiLabel.Align:= alTop;
  FAiLabel.WordWrap:= True;
  FAiMemo:= TMemo.Create(Self);
  FAiMemo.Parent:= FAiPanel;
  FAiMemo.Align:= alClient;
  FAiMemo.ReadOnly:= True;
  FAiMemo.WordWrap:= True;
  FAiMemo.ScrollBars:= ssVertical;

  FMemo:= TMemo.Create(Self);
  FMemo.Parent:= Self;
  FMemo.Align:= alClient;
  FMemo.ReadOnly:= True;
  FMemo.WordWrap:= False;
  FMemo.ScrollBars:= ssBoth;
  if not ThemeCodeFont(FMemo.Font, CurrentPPI) then
  begin
    FMemo.Font.Name:= DEFAULT_FONT_NAME;  // theme-ok: fallback with no editor font
    FMemo.Font.Size:= DEFAULT_FONT_SIZE;  // theme-ok: size of the fallback font above
  end;
  FMemo.Lines.Text:= AText;

  ApplyIdeTheme(Self, TDragLintReportTextForm);
end;

destructor TDragLintReportTextForm.Destroy;
begin
  if GReportTexts <> nil then GReportTexts.Remove(Self);
  inherited Destroy;
end;

procedure TDragLintReportTextForm.DoClose(var Action: TCloseAction);
begin
  inherited DoClose(Action);
  Action:= caFree;
end;

procedure TDragLintReportTextForm.HandleCopy(Sender: TObject);
begin
  Clipboard.AsText:= FMemo.Lines.Text;
end;

procedure TDragLintReportTextForm.HandleCopyAi(Sender: TObject);
begin
  Clipboard.AsText:= FAiLabel.Caption + sLineBreak + sLineBreak + FAiMemo.Lines.Text;
end;

{ Runs the engine's describe verb for this window's bundle; the model call is the engine's, never the plugin's. }
procedure TDragLintReportTextForm.HandleDescribe(Sender: TObject);
var
  Exe: string;
begin
  if not ResolveEngine(Exe) or not FileExists(Exe) then
  begin
    IdeShowMessage(MSG_PREFIX + 'drag-lint.exe was not found.');
    Exit;
  end;
  FBtnDescribe.Enabled:= False;
  FBtnDescribe.Caption:= 'Describing...';
  RunCliAsync(BuildDescribeCmdLine(Exe, FBundle, False),
    procedure(AExit: Integer; const AOut: string)
    begin
      HandleDescribeDone(AExit, AOut);
    end);
end;

procedure TDragLintReportTextForm.HandleDescribeDone(pExit: Integer; const pOutput: string);
begin
  FBtnDescribe.Enabled:= True;
  FBtnDescribe.Caption:= AI_DESCRIBE_BUTTON_CAPTION;
  if pExit <> 0 then
  begin
    IdeShowMessage(MSG_PREFIX + 'the description was not written (exit ' + IntToStr(pExit) + ').' + sLineBreak + sLineBreak + pOutput);
    Exit;
  end;
  var Lines:= TStringList.Create;
  try
    Lines.Text:= Trim(pOutput);
    if Lines.Count = 0 then Exit;
    FAiLabel.Caption:= Lines[0];
    Lines.Delete(0);
    FAiMemo.Lines.Text:= Trim(Lines.Text);
  finally
    Lines.Free;
  end;
  FAiPanel.Visible:= True;
  FBtnCopyAi.Visible:= True;
end;

procedure TDragLintReportTextForm.HandleClose(Sender: TObject);
begin
  Close;
end;

{ ---- target selection ---- }

function ActiveEditView: IOTAEditView;
var
  ESS: IOTAEditorServices;
begin
  Result:= nil;
  if Supports(BorlandIDEServices, IOTAEditorServices, ESS) then Result:= ESS.TopView;
  if (Result <> nil) and (Result.Buffer = nil) then Result:= nil;
end;

function ModuleIsModified(const pModule: IOTAModule): Boolean;
begin
  for var I: Integer:= 0 to pModule.ModuleFileCount - 1 do
    if pModule.ModuleFileEditors[I].Modified then Exit(True);
  Result:= False;
end;

{ False = the user cancelled. Asked only for caret questions: a modified buffer
  means the caret line may not be the line the index holds. }
function SaveAllIfModified: Boolean;
var
  MS: IOTAModuleServices;
  M : IOTAModule;
begin
  Result:= True;
  if not Supports(BorlandIDEServices, IOTAModuleServices, MS) then Exit;
  M:= MS.CurrentModule;
  if (M = nil) or not ModuleIsModified(M) then Exit;
  if IdeMessageDlg('The active unit has unsaved changes, so the caret line may not match the index.' +
                sLineBreak + sLineBreak + 'Save all first?', mtConfirmation, [mbYes, mbCancel], 0) <> mrYes then
    Exit(False);
  MS.SaveAll;
end;

function ReadFirstLine(const pFile: string): string;
begin
  Result:= '';
  if not FileExists(pFile) then Exit;
  try
    Result:= TSourceFile.ReadAllText(pFile, TSourcePage.Machine).Split([#10], 2)[0].TrimRight;
  except
    on EInOutError do Result:= ''; { an unreadable DFM only means no rewrite }
    on EEncodingError do Result:= '';
  end;
end;

{ Unit.TForm.Control -> <FormInstance>.Control when the unit's text DFM says
  the form class is TForm. The DFM is looked for beside the active file under
  the qname's unit name, then as the active file's own sibling. }
function ControlTargetFromDfm(const pQName, pInFile: string): string;
var
  UnitName : string;
  RootName : string;
  RootClass: string;
begin
  Result:= pQName;
  UnitName:= QNameUnitName(pQName);
  if UnitName = '' then Exit;
  for var Dfm: string in [ExtractFilePath(pInFile) + UnitName + '.dfm', ChangeFileExt(pInFile, '.dfm')] do
    if ParseDfmRootObject(ReadFirstLine(Dfm), RootName, RootClass) then
    begin
      Result:= FormControlTarget(pQName, RootName, RootClass);
      if Result <> pQName then Exit;
    end;
end;

var
  { The caret's typeat in flight; a newer report question supersedes it. Main thread
    only; freed at unit finalization, which abandons the run. }
  GCaretRun: TCliRunSlot = nil;
  { The index the user picked last when several cover a unit (ChooseCoveringIndex). }
  GPickedIndex: string = '';
  { The metrics run that finds the routine around the caret (1.70); same lifetime as GCaretRun. }
  GRoutineRun: TCliRunSlot = nil;

{ Hands pNext the routine whose body holds pLine ('' = none), from the file's metrics rows. }
procedure EnclosingRoutineThen(const pDb, pInFile: string; pLine: Integer; const pNext: TProc<string>);
begin
  if GRoutineRun = nil then GRoutineRun:= TCliRunSlot.Create;
  GRoutineRun.Start(LiveMetricsCmdLine(EngineExeOrEmpty, pDb, pInFile), TYPEAT_TIMEOUT_MS,
    procedure(AExitCode: Integer; const AOutput: string)
    begin
      var Rows: TArray<TRoutineMetric>:= ParseRoutineMetrics(AOutput);
      var At: Integer:= RoutineAtLine(Rows, pLine);
      pNext(if At >= 0 then Rows[At].Name else '');
    end);
end;

{ Hands ANext typeat's resolved name at the caret, or the bare identifier; for a routine
  question (pRoutine) the routine around the caret comes before the bare identifier
  (RoutineQuestionTarget: the caret on `raise` opened the box with the keyword or empty).
  IDE-MAINTHREAD-CLI: typeat can take TYPEAT_TIMEOUT_MS, so it runs off the main thread;
  the prompt comes up when it answers. The caret position and the fallback are read
  now, so moving the caret meanwhile changes neither. }
procedure CaretTargetThen(const pView: IOTAEditView; const pInFile: string; pRoutine: Boolean; const pNext: TProc<string>);
var
  Db      : string;
  Fallback: string;
begin
  Fallback:= IdentifierAtCursor;
  Db:= ResolvePrimaryIndexDb;
  if Db = '' then
  begin
    DebugLog('Reports: no project index for typeat -- using the identifier at the caret: ' + Fallback);
    pNext(Fallback);
    Exit;
  end;
  var Line: Integer:= pView.Position.Row;
  var Cmd: string:= Format('"%s" %s', [EngineExeOrEmpty, TypeAtCmdTail(pInFile, pView.Position.Row, pView.Position.Column, Db, DLExistingLibraryDb, 'json')]);
  DebugLog('Reports: ' + Cmd);
  if GCaretRun = nil then GCaretRun:= TCliRunSlot.Create;
  var InFile: string:= pInFile;
  GCaretRun.Start(Cmd, TYPEAT_TIMEOUT_MS,
    procedure(AExitCode: Integer; const AOutput: string)
    var
      Resolved: string;
    begin
      Resolved:= if AExitCode = 0 then ParseTypeAtResolved(AOutput) else '';
      if (Resolved <> '') or not pRoutine then pNext(RoutineQuestionTarget(Resolved, '', Fallback))
      else
        EnclosingRoutineThen(Db, InFile, Line,
          procedure(AEnclosing: string)
          begin
            pNext(RoutineQuestionTarget('', AEnclosing, Fallback));
          end);
    end);
end;

function PromptTarget(const pQuestion: TReportQuestion; var pTarget: string): Boolean;
begin
  Result:= IdeInputQuery('drag-lint Reports', pQuestion.Caption.TrimRight(['.']) + ' -- target:', pTarget);
  if not Result then
  begin
    DebugLog('Reports: target prompt cancelled');
    Exit;
  end;
  pTarget:= Trim(pTarget);
  Result:= IsValidReportTarget(pTarget);
  if not Result then
  begin
    DebugLog('Reports: target refused: [' + pTarget + ']');
    IdeShowMessage(MSG_PREFIX + 'the target must not be empty or contain a double-quote (").');
  end;
end;

{ path: the caret gives routine A only, so routine B (-To) is typed. }
function PromptSecondRoutine(const pQuestion: TReportQuestion; const pFrom: string; out pTo: string): Boolean;
begin
  pTo:= '';
  Result:= IdeInputQuery('drag-lint Reports', pQuestion.Caption.TrimRight(['.']) + ' -- from ' + pFrom +
                      sLineBreak + 'to routine (qualified name):', pTo);
  if not Result then
  begin
    DebugLog('Reports: second-routine prompt cancelled');
    Exit;
  end;
  pTo:= Trim(pTo);
  Result:= IsValidReportTarget(pTo);
  if not Result then
  begin
    DebugLog('Reports: second routine refused: [' + pTo + ']');
    IdeShowMessage(MSG_PREFIX + 'the routine must not be empty or contain a double-quote (").');
  end;
end;

{ Works out the question's target and hands it to pNext: at once, or from the caret's
  typeat when that answers. pNext does not run when the user cancels a prompt. }
procedure ChooseTargetThen(const pQuestion: TReportQuestion; const pInFile: string; const pNext: TProc<string>);
var
  View  : IOTAEditView;
  Target: string;
  Q     : TReportQuestion;
begin
  Q:= pQuestion;
  case Q.Kind of
    rtkProject: pNext(PROJECT_TARGET);
    rtkUnit   :
      begin
        Target:= ChangeFileExt(ExtractFileName(pInFile), '');
        if PromptTarget(Q, Target) then pNext(Target);
      end;
    rtkName   :
      begin
        Target:= '';
        if PromptTarget(Q, Target) then pNext(Target);
      end;
  else
    if not SaveAllIfModified then
    begin
      DebugLog('Reports: save-first prompt cancelled');
      Exit;
    end;
    View:= ActiveEditView;
    if View = nil then
    begin
      DebugLog('Reports: no active editor');
      IdeShowMessage(MSG_PREFIX + 'no active editor.');
      Exit;
    end;
    var InFile: string:= pInFile;
    var Next: TProc<string>:= pNext;
    CaretTargetThen(View, InFile, Q.Kind = rtkRoutine,
      procedure(ACaret: string)
      var
        Chosen: string;
      begin
        Chosen:= if QuestionTakesFormControl(Q.Id) then ControlTargetFromDfm(ACaret, InFile) else ACaret;
        if PromptTarget(Q, Chosen) then Next(Chosen);
      end);
  end;
end;

{ ---- the answer ---- }

procedure ShowReportText(const pCaption, pText: string; const pBundle: string = '');
begin
  TDragLintReportTextForm.CreateReport(nil, pCaption, pText, pBundle).Show;
end;

function SectionReindexJob(const pExe, pSection: string): TDragLintJob;
begin
  Result:= TDragLintJob.Create;
  Result.Kind       := jkReindex;
  Result.Title      := 'Reindex ' + pSection;
  Result.CoalesceKey:= 'index-section:' + LowerCase(pSection);
  Result.CmdLine    := Format('"%s" index --all --only %s', [pExe, pSection]);
  Result.TimeoutMs  := INDEX_JOB_TIMEOUT_MS;
  Result.Streaming  := False;
end;

procedure OfferReindex(const pOutput: string);
var
  Cmds: TArray<TReindexCommand>;
  Msg : string;
begin
  Cmds:= ParseReindexCommands(pOutput);
  Msg:= MSG_PREFIX + 'an index is stale, so the answer would be short or wrong.' +
        sLineBreak + sLineBreak + AskReportReason(pOutput);
  if Length(Cmds) = 0 then
  begin
    IdeShowMessage(Msg + sLineBreak + sLineBreak +
                'No incremental reindex command could be derived for it; refresh that index, then ask again.');
    Exit;
  end;
  if IdeMessageDlg(Msg + sLineBreak + sLineBreak +
                'Run the incremental reindex now, in the background? Ask the question again when it finishes.',
                mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;
  var Exe: string;
  if not RequireEngine(Exe) then
  begin
    IdeMessageDlg(ENGINE_NOT_FOUND_MSG, mtWarning, [mbOK], 0);
    Exit;
  end;
  for var Cmd: TReindexCommand in Cmds do
    if Cmd.Kind = rikProject then JobQueue.Enqueue(BuildProjectIndexJob(Exe, Cmd.ProjectFile, Cmd.Db, ''))
    else JobQueue.Enqueue(SectionReindexJob(Exe, Cmd.Section));
end;

{ No index covers pFile, the unit the question was asked from. An IDE user has no command line for the engine's advice, so the
  active project is named and the Rebuild Index action is offered; that one asks before it registers a project. }
procedure OfferIndexForFile(const pFile: string);
var
  Db       : string;
  Claimants: TArray<string>;
begin
  var Project: string:= GetActiveProjectFilePath;
  DebugLog(Format('Reports: no index covers %s (active project "%s")', [pFile, Project]));
  if Project = '' then
  begin
    IdeShowMessage(MSG_PREFIX + NoIndexSentence(pFile) + sLineBreak + sLineBreak +
      'Open the project that uses this unit, then ask the question again.');
    Exit;
  end;
  if ManifestDbForProject(Project, Db, Claimants) <> pdmUnique then
    RebuildActiveProjectIndex(NoIndexSentence(pFile))
  else if IdeMessageDlg(MSG_PREFIX + NotInProjectIndexQuestion(pFile, Project), mtConfirmation, [mbYes, mbNo], 0) = mrYes then
    RebuildActiveProjectIndex;
end;

{ 1.60 CHARTFRAME: the answer's bundle into the drag-lint Chart panel -- a menu click as a new tab, a recentre as a
  navigation of the active tab (so back returns to the chart before). }
procedure ShowAnswerInPanel(const pQuestionId, pTarget, pOutput, pInFile: string; pRecentre: Boolean);
begin
  var Bundle: string:= ParseAskBundleDir(pOutput);
  if (Bundle = '') or not FileExists(BundleIndexHtml(Bundle)) then
  begin
    DebugLog(Format('Reports: %s %s -> no bundle page to show (BUNDLE "%s")', [pQuestionId, pTarget, Bundle]));
    Exit;
  end;
  ShowChartBundle(Bundle, pQuestionId + ' ' + pTarget, if pRecentre then ctmCurrent else ctmNew, pInFile);
end;

{ Several indexes cover the unit. The active project decides; when its index is not one of them, pKept (an earlier pick,
  '' = none) does, else the user picks. The question then runs again on the chosen index. '' = cancelled. }
function ChooseCoveringIndex(const pIndexes: TArray<string>; const pKept: string): string;
const
  { every button has a hint line under it: more would not fit a small screen }
  MAX_CHOICES = 8;
var
  Db       : string;
  Claimants: TArray<string>;
  Names    : TArray<string>;
begin
  if ManifestDbForProject(GetActiveProjectFilePath, Db, Claimants) <> pdmUnique then Db:= '';
  Result:= ActiveIndexAmong(pIndexes, Db);
  if Result = '' then Result:= ActiveIndexAmong(pIndexes, pKept);
  if Result <> '' then Exit;
  Names:= nil;
  var Shown: TArray<string>:= Copy(pIndexes, 0, MAX_CHOICES);
  for var Index: string in Shown do Names:= Names + [ChangeFileExt(ExtractFileName(Index), '')];
  var Text: string:= 'The question reads one project index. The active project is not one of the projects that use this unit; ' +
    'make one of them the active project and you are not asked again.';
  if Length(pIndexes) > MAX_CHOICES then
    Text:= Text + Format(' The first %d of %d are shown.', [MAX_CHOICES, Length(pIndexes)]);
  var Picked: Integer:= IdeChoiceDlg('drag-lint Reports', 'Several projects use this unit. Answer for which one?', Text, Names, Shown);
  if Picked < 0 then Exit;
  Result:= Shown[Picked];
  GPickedIndex:= Result;
end;

{ Lets the user choose the index file a question compares with; '' = cancelled. }
function PickOtherIndex(const pQuestion: string): string;
begin
  Result:= '';
  if IdeMessageDlg(MSG_PREFIX + pQuestion, mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;
  var Dialog: TOpenDialog:= TOpenDialog.Create(nil);
  try
    Dialog.Title:= 'drag-lint: the other index';
    Dialog.Filter:= 'Indexes (*.sqlite)|*.sqlite|All files (*.*)|*.*';
    Dialog.Options:= [ofFileMustExist, ofPathMustExist];
    if Dialog.Execute then Result:= Dialog.FileName;
  finally
    Dialog.Free;
  end;
end;

{ The engine refused the question. When the typed name fits several symbols the user picks one and pAskAbout(name, picked) asks
  again; a question over two indexes gets the other one in pAskWith; every other refusal is shown. }
procedure HandleRefusal(const pOutput: string; const pAskAbout: TProc<string, string>; const pAskWith: TProc<string>);
var
  Name  : string;
  Places: TArray<string>;
  More  : Integer;
begin
  var OtherIndex: string:= OtherIndexQuestion(pOutput);
  if OtherIndex <> '' then
  begin
    var Other: string:= PickOtherIndex(OtherIndex);
    DebugLog('Reports: the other index -> "' + Other + '"');
    if Other <> '' then pAskWith(Other);
    Exit;
  end;
  var Names: TArray<string>:= AmbiguousTargetsOf(pOutput, Name, Places, More);
  if Names = nil then
  begin
    IdeShowMessage(MSG_PREFIX + 'the question was refused.' + sLineBreak + sLineBreak + AskReportReason(pOutput));
    Exit;
  end;
  var Prompt: string:= Format('%d symbols are named %s. Which one?', [Length(Names) + More, Name]);
  if More > 0 then
    Prompt:= Prompt + Format(' The first %d are listed; for another one, ask again with Class.Member as the target.', [Length(Names)]);
  var Picked: Integer:= IdePickFromList('drag-lint Reports', Prompt, Places);
  DebugLog(Format('Reports: "%s" names %d symbols -> pick %d', [Name, Length(Names) + More, Picked]));
  if Picked >= 0 then pAskAbout(Name, Names[Picked]);
end;

{ pPanelInFile <> '' = the run was asked without --open for the chart panel (its --in file); pRecentre = asked from
  the panel itself: the answer only navigates the panel (no text window, clipboard untouched). pAskOn runs the same question
  again on the index chosen here, pAskAbout about the symbol chosen here, pAskWith compared with the index chosen here. }
procedure HandleReportDone(const pQuestionId, pTarget: string; pExit: Integer; const pOutput, pPanelInFile: string;
  pRecentre: Boolean; const pAskOn: TProc<string>; const pAskAbout: TProc<string, string>;
  const pAskWith: TProc<string>);
var
  Text: string;
begin
  DebugLog(Format('Reports: %s %s -> exit %d', [pQuestionId, pTarget, pExit]));
  case pExit of
    ASK_EXIT_ANSWERED:
      begin
        if pPanelInFile <> '' then ShowAnswerInPanel(pQuestionId, pTarget, pOutput, pPanelInFile, pRecentre);
        if pRecentre then Exit;
        Text:= FormatReportAsDocInsight(pQuestionId, pTarget, Now, pOutput);
        { 1.70 REPORTS-CLIPBOARD: nothing is copied by itself; the window's Copy button does it on a click. }
        ShowReportText(Format('drag-lint report: %s -- %s', [pQuestionId, pTarget]), Text, ParseAskBundleDir(pOutput));
      end;
    ASK_EXIT_REFUSED:
      HandleRefusal(pOutput, pAskAbout, pAskWith);
    ASK_EXIT_SETUP:
      begin
        var TooOld:= AskEngineTooOldMessage(pExit, pOutput);
        var Unindexed:= UnindexedFileOf(pOutput);
        var Covering: TArray<string>:= CoveringIndexesOf(pOutput);
        if TooOld <> '' then
          IdeShowMessage(MSG_PREFIX + TooOld)
        else if Unindexed <> '' then
          OfferIndexForFile(Unindexed)
        else if Length(Covering) > 0 then
        begin
          { a click in the chart panel stays on the index picked for the chart }
          var Db: string:= ChooseCoveringIndex(Covering, if pRecentre then GPickedIndex else '');
          DebugLog(Format('Reports: %d indexes cover the unit -> "%s"', [Length(Covering), Db]));
          if Db <> '' then pAskOn(Db);
        end
        else
          IdeShowMessage(MSG_PREFIX + 'setup problem -- the question could not be run, for this reason:' + sLineBreak + sLineBreak +
                      AskReportReason(pOutput));
      end;
    ASK_EXIT_STALE:
      OfferReindex(pOutput);
  else
    IdeShowMessage(Format(MSG_PREFIX + 'drag-lint ask ended with exit %d.', [pExit]) + sLineBreak + sLineBreak +
                AskReportReason(pOutput));
  end;
end;

{ Runs one report with a progress window (1.52 REPPROG): a marquee, the elapsed
  seconds and Cancel. Cancel kills THIS run's child only and shows nothing. The
  report's DB is held on the job queue for the run, so no reindex or lint-all on it
  STARTS under the report (one already running is not stopped). }
procedure StartReport(const pQuestionId, pTarget, pCmdLine: string; const pPanelInFile: string = '';
  pRecentre: Boolean = False);
var
  Db  : string;
  Form: TDragLintReportProgressForm;
begin
  DebugLog('Reports: run ' + pCmdLine);
  Db:= ResolvePrimaryIndexDb;
  if Db <> '' then JobQueue.HoldDb(Db);
  Form:= TDragLintReportProgressForm.CreateRun(Application, Format('Report %s -- %s', [pQuestionId, pTarget]),
    pCmdLine, REPORT_TIMEOUT_MS,
    procedure(AExit: Integer; const AOut: string)
    begin
      if Db <> '' then JobQueue.ReleaseDb(Db);
      HandleReportDone(pQuestionId, pTarget, AExit, AOut, pPanelInFile, pRecentre,
        procedure(ADb: string)
        begin
          StartReport(pQuestionId, pTarget, AskCmdLineOnIndex(pCmdLine, ADb), pPanelInFile, pRecentre);
        end,
        procedure(AName, APicked: string)
        begin
          StartReport(pQuestionId, if SameText(AName, pTarget) then APicked else pTarget,
            AskCmdLineOnTarget(pCmdLine, AName, APicked), pPanelInFile, pRecentre);
        end,
        procedure(AOther: string)
        begin
          StartReport(pQuestionId, pTarget, AskCmdLineWithOtherIndex(pCmdLine, AOther), pPanelInFile, pRecentre);
        end);
    end,
    procedure
    begin
      if Db <> '' then JobQueue.ReleaseDb(Db);
      DebugLog(Format('Reports: %s %s -> cancelled', [pQuestionId, pTarget]));
    end);
  ApplyIdeTheme(Form, TDragLintReportProgressForm);
  Form.Show;
end;
{ ---- public ---- }

procedure BuildReportsMenu(pParent: TMenuItem; const pAddItem: TReportsAddItem;
  const pAddSeparator: TReportsAddSeparator; const pAddHeader: TReportsAddHeader);
var
  First: Boolean;
begin
  First:= True;
  for var Kind: TReportTargetKind:= Low(TReportTargetKind) to High(TReportTargetKind) do
  begin
    if not First then pAddSeparator(pParent);
    First:= False;
    pAddHeader(pParent, ReportGroupCaption(Kind));
    for var I: Integer:= Low(REPORT_QUESTIONS) to High(REPORT_QUESTIONS) do
      if REPORT_QUESTIONS[I].Kind = Kind then pAddItem(pParent, REPORT_QUESTIONS[I].Caption, I).Tag:= I;
  end;
  { The 'Forms for testers (CSV)...' item follows these groups; RegisterDragLintMenu
    (DragLint.Plugin.Editor) adds it, because its handler lives there. }
end;

{ Everything a run needs besides the target; says plainly what is missing. }
function ResolveRunTools(out pExe, pInFile: string): Boolean;
var
  Problem: string;
begin
  ResolveEngine(pExe);
  pInFile:= '';
  var View: IOTAEditView:= ActiveEditView;
  if View <> nil then pInFile:= View.Buffer.FileName;
  if (pExe = '') or not FileExists(pExe) then
    Problem:= 'drag-lint.exe was not found' + (if pExe = '' then '.' else ' at ' + pExe + '.')
  else if pInFile = '' then
    Problem:= 'open a unit of the project first -- the report finds the index from the active file.'
  else
    Problem:= '';
  Result:= Problem = '';
  if not Result then
  begin
    DebugLog('Reports: ' + Problem);
    IdeShowMessage(MSG_PREFIX + Problem);
  end;
end;

procedure InvokeReportQuestionAt(Sender: TObject; pIndex: Integer);
var
  Exe    : string;
  InFile : string;
  Q      : TReportQuestion;
  Problem: string;
begin
  DebugLog(Format('Reports: click question index %d (sender %s)',
    [pIndex, if Sender = nil then 'nil' else Sender.ClassName]));
  if not ReportClickQuestion(Sender, pIndex, Q, Problem) then
  begin
    DebugLog('Reports: ' + Problem);
    IdeShowMessage(MSG_PREFIX + Problem);
    Exit;
  end;
  if not ResolveRunTools(Exe, InFile) then Exit;
  var ExeName: string:= Exe;
  var FromFile: string:= InFile;
  ChooseTargetThen(Q, InFile,
    procedure(ATarget: string)
    var
      ToName: string;
    begin
      ToName:= '';
      if QuestionTakesSecondRoutine(Q.Id) and not PromptSecondRoutine(Q, ATarget, ToName) then Exit;
      var Shown: string:= if ToName = '' then ATarget else ATarget + ' -> ' + ToName;
      { 1.60: with drag-lint-view.exe installed the chart opens in the panel, so the engine must not open the
        browser too }
      var UsePanel: Boolean:= ChartPanelAvailable;
      StartReport(Q.Id, Shown, BuildAskCmdLine(ExeName, Q.Id, ATarget, FromFile, ToName, not UsePanel),
        if UsePanel then FromFile else '');
    end);
end;

{ 1.60 CHARTFRAME: a recentre clicked in the chart page (relayed by drag-lint-view.exe): the same ask as a menu
  click, without --open, its bundle navigating the panel's active tab. Every value comes from another process, so
  the question must be in the catalog and the target must pass IsValidReportTarget. }
procedure RecentreFromChart(const pQuestion, pTarget, pInFile: string);
var
  Q  : TReportQuestion;
  Exe: string;
begin
  DebugLog(Format('Reports: recentre %s on %s', [pQuestion, pTarget]));
  if not FindReportQuestion(pQuestion, Q) or QuestionTakesSecondRoutine(Q.Id) or not IsValidReportTarget(pTarget) then
  begin
    DebugLog('Reports: recentre refused (unknown question, a two-routine question, or a bad target)');
    Exit;
  end;
  var InFile: string:= pInFile;
  if InFile = '' then
  begin
    var View: IOTAEditView:= ActiveEditView;
    if View <> nil then InFile:= View.Buffer.FileName;
  end;
  if not ResolveEngine(Exe) or not FileExists(Exe) or (InFile = '') then
  begin
    IdeShowMessage(MSG_PREFIX + 'the recentre needs drag-lint.exe and an open unit of the project.');
    Exit;
  end;
  StartReport(Q.Id, pTarget, BuildAskCmdLine(Exe, Q.Id, pTarget, InFile, '', False), InFile, True);
end;

initialization
  GReportTexts:= TList<TDragLintReportTextForm>.Create;
  SetChartRecentreHandler(RecentreFromChart);

finalization
  SetChartRecentreHandler(nil);
  while (GReportTexts <> nil) and (GReportTexts.Count > 0) do GReportTexts.Last.Free;
  FreeAndNil(GReportTexts);
  FreeAndNil(GCaretRun);
  FreeAndNil(GRoutineRun);

end.
