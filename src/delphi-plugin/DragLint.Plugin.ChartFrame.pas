unit DragLint.Plugin.ChartFrame;

{ drag-lint 1.60 (PLAN-160 item 2, G77 plan S2 items 2-4) -- the dockable "drag-lint Chart" window of the IDE plugin.

  WHAT IT DOES. An `ask` answer from the drag-lint > Reports menu opens here instead of the browser. The window hosts
  drag-lint-view.exe (lane VIEWHOST, a Win64 WebView2 host) as a child window through TChartHostPanel
  (DragLint.Plugin.ChartHost, the IDE-free half, driver-tested against a stub host). One host process per window;
  every further chart is a new TAB (Q-G77-5). The host has ONE WebView (VIEWHOST), so this frame owns the tab list
  (TChartTabs) and the page draws it as its tab strip (posted on every page "ready"); a tab click is a navigate, a
  recentre navigates the active tab. Back / forward are the WebView2 history (the page's own buttons); they cross
  tabs, and the strip follows the loaded page.

  ROUND TRIP. The page posts open / recentre to the host (spec 3.2); the host relays them to this window as
  WM_COPYDATA (CONTRACTS.md section 2.1); old bundles' draglint: links arrive as "link" and are opened the same way. open -> the plugin's own open-source pipe, the IDE's existing open-at-line
  path (gated by IsOpenableSourcePath, opened on the main thread). recentre -> the handler DragLint.Plugin.Reports
  registers (SetChartRecentreHandler) runs `ask <question> --target <qname>` like a menu click, and its bundle comes
  back here with ctmCurrent.

  FALLBACK (S2 item 4). No host exe beside the plugin or the engine -> ChartPanelAvailable is False and Reports keeps
  `--open` (the browser), exactly as before 1.60. A host that exits before it docks (1 = skeleton, 2 = usage, 3 = no
  WebView2 runtime, or no dock within 12 s) -> the frame says why and opens every chart it was given in the default
  browser.

  NO ORPHAN HOST. The host is created suspended, put in the drag-lint kill-on-close job, then resumed; it is given
  --parent-pid of the IDE; the frame's destruction kills it. Registration is lazy (first chart), so the IDE does not
  restore an empty chart window from a saved desktop.

  A code-built frame still needs its .dfm (C:\Projects\Delphi_IDE_OptionsPage_HOWTO.md, EResNotFound). }

interface

uses
  DragLint.Plugin.ChartHost  // dl:ok uses-global-census@1206 -- the unit uses ChartHost's TYPES and routines (TChartHostPanel, TChartTabs, the codec), not its globals; the census counts globals only
  ;

type
  /// <summary>Runs a recentre asked from the chart page: the same question again on a new target.</summary>
  /// <param name="pQuestion">The ask question id the page names (e.g. 'butterfly').</param>
  /// <param name="pTarget">The new --target (qualified name).</param>
  /// <param name="pInFile">The --in file of the chart shown last ('' when unknown).</param>
  TChartRecentreProc = reference to procedure(const pQuestion, pTarget, pInFile: string);

/// <summary>Whether the chart panel can be used: drag-lint-view.exe sits beside the plugin BPL or the engine.</summary>
/// <returns>True when the host exe was found; Reports then asks without --open and calls ShowChartBundle.</returns>
function ChartPanelAvailable: Boolean;

/// <summary>Shows a bundle in the drag-lint Chart window, creating and showing the window when needed.</summary>
/// <param name="pBundle">The bundle folder (the BUNDLE line of the ask answer) or an .html file.</param>
/// <param name="pTitle">The tab title.</param>
/// <param name="pMode">ctmNew = a new tab (a menu click); ctmCurrent = navigate the active tab (a recentre).</param>
/// <param name="pInFile">The --in file the ask used; remembered for the next recentre.</param>
/// <remarks>Main thread only. When the host cannot be used the bundle opens in the default browser and the window
/// says why; nothing is raised.</remarks>
procedure ShowChartBundle(const pBundle, pTitle: string; pMode: TChartTabMode; const pInFile: string);

/// <summary>Sets the handler that runs a recentre from the chart page (DragLint.Plugin.Reports sets it).</summary>
/// <param name="pProc">The handler; nil clears it, and a recentre is then only logged.</param>
procedure SetChartRecentreHandler(const pProc: TChartRecentreProc);

/// <summary>Unregisters the dockable form and forgets it. Idempotent; the IDE frees the window, whose frame kills
/// the host.</summary>
procedure UnregisterDragLintChart;

implementation

uses
  Winapi.Windows
  , Winapi.ShellAPI
  , System.SysUtils
  , System.Classes
  , System.IniFiles
  , Vcl.Controls
  , Vcl.Forms
  , Vcl.StdCtrls
  , Vcl.ExtCtrls
  , Vcl.ComCtrls
  , Vcl.ActnList
  , Vcl.ImgList
  , Vcl.Menus
  , DesignIntf  { TEditState / TEditAction }
  , ToolsAPI
  , DragLint.Plugin.ExeResolver
  , DragLint.Plugin.LspClient
  ;

{$R *.dfm}

type
  TDragLintChartFrame = class(TCustomFrame)
  private
    FStatus: TLabel;
    FHost: TChartHostPanel;
    FLaunchTimer: TTimer;
    FTabs: TChartTabs;
    FLaunchedBundle: string;  { the bundle on the host's command line }
    FInFile: string;
    FUnshown: TStringList;  { index.html of every bundle given since the last launch, until the host docks }
    procedure HandleLaunchTimer(Sender: TObject);
    procedure HandleEmbedded(Sender: TObject);
    procedure HandleHostExit(Sender: TObject; pExitCode: Cardinal);
    procedure HandleWindowRecreated(Sender: TObject);
    procedure HandleChartEvent(Sender: TObject; const pEvent: TChartEvent);
    procedure SetStatus(const pText: string);
    procedure FallBackToBrowser;
    procedure NavigateTo(const pBundle: string);
    procedure PostTabs;
    function ActiveBundle: string;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure ShowBundle(const pBundle, pTitle: string; pMode: TChartTabMode; const pInFile: string);
  end;

  TDragLintChartDockable = class(TInterfacedObject, INTACustomDockableForm)
  public
    function GetCaption: string;
    function GetIdentifier: string;
    function GetFrameClass: TCustomFrameClass;
    procedure FrameCreated(AFrame: TCustomFrame);
    function GetMenuActionList: TCustomActionList;
    function GetMenuImageList: TCustomImageList;
    procedure CustomizePopupMenu(APopupMenu: TPopupMenu);
    function GetToolBarActionList: TCustomActionList;
    function GetToolBarImageList: TCustomImageList;
    procedure CustomizeToolBar(AToolBar: TToolBar);
    procedure SaveWindowState(ADesktop: TCustomIniFile; const ASection: string; AIsProject: Boolean);
    procedure LoadWindowState(ADesktop: TCustomIniFile; const ASection: string);
    function GetEditState: TEditState;
    function EditAction(AAction: TEditAction): Boolean;
  end;

  TChartFormWatch = class(TComponent)
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  end;

const
  CHART_IDENTIFIER = 'DragLintChartDockable';
  CHART_CAPTION = 'drag-lint Chart';
  LOG_PREFIX = 'Chart: ';
  LAUNCH_DELAY_MS = 50;

var
  GChartDockable: INTACustomDockableForm = nil;
  GChartForm: TCustomForm = nil;
  GChartRegistered: Boolean = False;
  GChartWatch: TChartFormWatch = nil;  // dl:ok global-form-variable@185a -- a TComponent free-notification sink, created once, freed in UnregisterDragLintChart
  GChartFrame: TDragLintChartFrame = nil;  // dl:ok global-form-variable@764f -- a weak pointer to the IDE-owned frame, set and cleared by the frame itself
  GRecentre: TChartRecentreProc = nil;

function FindViewHostExe: string;
var
  Engine: string;
begin
  Result:= ExtractFilePath(GetModuleName(HInstance)) + VIEW_HOST_EXE;  { next to the BPL }
  if FileExists(Result) then Exit;
  if ResolveEngine(Engine) and (Engine <> '') then
  begin
    Result:= ExtractFilePath(Engine) + VIEW_HOST_EXE;  { next to drag-lint.exe }
    if FileExists(Result) then Exit;
  end;
  Result:= '';
end;

procedure OpenInBrowser(const pHtml: string);
begin
  if (pHtml <> '') and FileExists(pHtml) then
    ShellExecute(0, 'open', PChar(pHtml), nil, nil, SW_SHOWNORMAL);
end;

{ ---- frame ----------------------------------------------------------------- }

constructor TDragLintChartFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FUnshown:= TStringList.Create;
  FTabs:= TChartTabs.Create;

  FStatus:= TLabel.Create(Self);
  FStatus.Parent:= Self;
  FStatus.Align:= alTop;
  FStatus.Alignment:= taCenter;
  FStatus.WordWrap:= True;
  FStatus.Caption:= 'Ask a question from drag-lint > Reports; its chart opens here.';

  FHost:= TChartHostPanel.Create(Self);
  FHost.Parent:= Self;
  FHost.Align:= alClient;
  FHost.OnEmbedded:= HandleEmbedded;
  FHost.OnHostExit:= HandleHostExit;
  FHost.OnWindowRecreated:= HandleWindowRecreated;
  FHost.OnChartEvent:= HandleChartEvent;

  { the launch waits one message turn: the panel needs a stable window handle to host the viewer (as GraphWindow) }
  FLaunchTimer:= TTimer.Create(Self);
  FLaunchTimer.Enabled:= False;
  FLaunchTimer.Interval:= LAUNCH_DELAY_MS;
  FLaunchTimer.OnTimer:= HandleLaunchTimer;

  GChartFrame:= Self;
end;

destructor TDragLintChartFrame.Destroy;
begin
  if GChartFrame = Self then GChartFrame:= nil;
  if FHost <> nil then FHost.KillHost;  { the panel does it too; explicit, so no host outlives the window }
  FTabs.Free;
  FUnshown.Free;
  inherited Destroy;
end;

procedure TDragLintChartFrame.SetStatus(const pText: string);
begin
  FStatus.Caption:= pText;
  FStatus.Visible:= pText <> '';
end;

function TDragLintChartFrame.ActiveBundle: string;
begin
  if not FTabs.Activate(FTabs.ActiveId, Result) then Result:= '';
end;

procedure TDragLintChartFrame.NavigateTo(const pBundle: string);
begin
  if FHost.Send(EncodeNavigate(pBundle)) then Exit;
  DebugLog(LOG_PREFIX + 'the viewer did not take ' + pBundle + '; opened in the browser');
  OpenInBrowser(BundleIndexHtml(pBundle));
end;

procedure TDragLintChartFrame.PostTabs;
begin
  FHost.Send(EncodePagePost(FTabs.TabsJson));
end;

procedure TDragLintChartFrame.ShowBundle(const pBundle, pTitle: string; pMode: TChartTabMode; const pInFile: string);
begin
  if pInFile <> '' then FInFile:= pInFile;
  if pMode = ctmCurrent then FTabs.ReplaceActive(pBundle, pTitle) else FTabs.Add(pBundle, pTitle);
  case FHost.State of
    chsIdle:
      begin
        FUnshown.Add(BundleIndexHtml(pBundle));
        if not FLaunchTimer.Enabled then
        begin
          SetStatus('Starting the chart viewer...');
          FLaunchTimer.Enabled:= True;
        end;
      end;
    chsStarting:
      FUnshown.Add(BundleIndexHtml(pBundle));  { HandleEmbedded navigates to the active tab once docked }
    chsEmbedded:
      NavigateTo(pBundle);
  end;
end;

procedure TDragLintChartFrame.HandleLaunchTimer(Sender: TObject);
var
  Exe: string;
begin
  FLaunchTimer.Enabled:= False;
  Exe:= FindViewHostExe;
  if Exe = '' then
  begin
    SetStatus(VIEW_HOST_EXE + ' was not found beside the plugin or the engine; the chart opened in your browser.');
    FallBackToBrowser;
    Exit;
  end;
  FLaunchedBundle:= ActiveBundle;
  DebugLog(LOG_PREFIX + 'launch ' + Exe + ' for ' + FLaunchedBundle);
  if not FHost.Launch(Exe, FLaunchedBundle, GetCurrentProcessId) then
  begin
    SetStatus(Format('%s could not be started (error %d); the chart opened in your browser.',
      [VIEW_HOST_EXE, FHost.LastLaunchError]));
    FallBackToBrowser;
  end;
end;

procedure TDragLintChartFrame.HandleEmbedded(Sender: TObject);
begin
  FUnshown.Clear;
  SetStatus('');
  DebugLog(LOG_PREFIX + 'viewer docked');
  { a chart asked while the host was starting: show the active tab now (the strip follows on its "ready") }
  var B: string:= ActiveBundle;
  if (B <> '') and not SameText(B, FLaunchedBundle) then NavigateTo(B);
end;

procedure TDragLintChartFrame.FallBackToBrowser;
begin
  for var Html: string in FUnshown do OpenInBrowser(Html);
  FUnshown.Clear;
  FTabs.Free;  { those charts live in the browser now }
  FTabs:= TChartTabs.Create;
end;

procedure TDragLintChartFrame.HandleHostExit(Sender: TObject; pExitCode: Cardinal);
var
  Kind: TViewHostExit;
begin
  Kind:= ClassifyViewHostExit(pExitCode);
  DebugLog(Format(LOG_PREFIX + 'viewer ended, exit %d', [pExitCode]));
  if FUnshown.Count > 0 then
  begin
    { it never docked: everything it was given goes to the browser }
    SetStatus(ViewHostExitMessage(pExitCode));
    if ViewHostExitFallsBack(Kind) then FallBackToBrowser else FUnshown.Clear;
  end
  else
    SetStatus(if Kind = vheClosed then 'The chart viewer was closed; the next chart starts it again.'
      else Format('The chart viewer ended (exit code %d); the next chart starts it again.', [pExitCode]));
end;

procedure TDragLintChartFrame.HandleWindowRecreated(Sender: TObject);
begin
  { a dock / undock / style change gave the panel a new window and closed the viewer with the old one: start it
    again on the active tab; its page "ready" redraws the strip from FTabs }
  var B: string:= ActiveBundle;
  DebugLog(LOG_PREFIX + 'panel window recreated; restarting the viewer on ' + B);
  if B = '' then Exit;
  FUnshown.Add(BundleIndexHtml(B));
  SetStatus('Restarting the chart viewer...');
  FLaunchTimer.Enabled:= True;
end;

procedure TDragLintChartFrame.HandleChartEvent(Sender: TObject; const pEvent: TChartEvent);
var
  B: string;
begin
  case pEvent.Kind of
    cekOpen:
      if not SendOpenSource(pEvent.FileName, pEvent.Line) then
        DebugLog(Format(LOG_PREFIX + 'open %s:%d not delivered (open-source pipe not listening?)',
          [pEvent.FileName, pEvent.Line]));
    cekRecentre:
      begin
        DebugLog(Format(LOG_PREFIX + 'recentre %s on %s', [pEvent.Question, pEvent.Target]));
        if Assigned(GRecentre) then GRecentre(pEvent.Question, pEvent.Target, FInFile);
      end;
    cekTab:
      if FTabs.Activate(pEvent.Id, B) then NavigateTo(B);
    cekCloseTab:
      if FTabs.Close(pEvent.Id, B) then
      begin
        if B <> '' then NavigateTo(B) else PostTabs;
      end;
    cekReady:
      PostTabs;  { the page's listener is up: draw the strip }
    cekLoaded:
      if FTabs.ActivateByUrl(pEvent.Text) then PostTabs;  { back / forward may land on another tab's chart }
    cekNavFail:
      DebugLog(Format(LOG_PREFIX + 'navigation failed (status %d): %s', [pEvent.Status, pEvent.Text]));
    cekHostError:
      DebugLog(LOG_PREFIX + 'viewer refused a command: ' + pEvent.Text);
  end;
end;

{ ---- free watcher ----------------------------------------------------------- }

procedure TChartFormWatch.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited Notification(AComponent, AOperation);
  if (AOperation = opRemove) and (AComponent = GChartForm) then GChartForm:= nil;
end;

{ ---- INTACustomDockableForm ------------------------------------------------- }

function TDragLintChartDockable.GetCaption: string;
begin
  Result:= CHART_CAPTION;
end;

function TDragLintChartDockable.GetIdentifier: string;
begin
  Result:= CHART_IDENTIFIER;
end;

function TDragLintChartDockable.GetFrameClass: TCustomFrameClass;
begin
  Result:= TDragLintChartFrame;
end;

procedure TDragLintChartDockable.FrameCreated(AFrame: TCustomFrame);  // dl:ok empty-procedure-body@3642 -- INTACustomDockableForm member this window does not use
begin
end;

function TDragLintChartDockable.GetMenuActionList: TCustomActionList;
begin
  Result:= nil;
end;

function TDragLintChartDockable.GetMenuImageList: TCustomImageList;
begin
  Result:= nil;
end;

procedure TDragLintChartDockable.CustomizePopupMenu(APopupMenu: TPopupMenu);  // dl:ok empty-procedure-body@b952 -- INTACustomDockableForm member this window does not use
begin
end;

function TDragLintChartDockable.GetToolBarActionList: TCustomActionList;
begin
  Result:= nil;
end;

function TDragLintChartDockable.GetToolBarImageList: TCustomImageList;
begin
  Result:= nil;
end;

procedure TDragLintChartDockable.CustomizeToolBar(AToolBar: TToolBar);  // dl:ok empty-procedure-body@013f -- INTACustomDockableForm member this window does not use
begin
end;

procedure TDragLintChartDockable.SaveWindowState(ADesktop: TCustomIniFile; const ASection: string; AIsProject: Boolean);  // dl:ok empty-procedure-body@23c4 -- INTACustomDockableForm member this window does not use
begin
end;

procedure TDragLintChartDockable.LoadWindowState(ADesktop: TCustomIniFile; const ASection: string);  // dl:ok empty-procedure-body@dc54 -- INTACustomDockableForm member this window does not use
begin
end;

function TDragLintChartDockable.GetEditState: TEditState;
begin
  Result:= [];
end;

function TDragLintChartDockable.EditAction(AAction: TEditAction): Boolean;
begin
  Result:= False;
end;

{ ---- public ------------------------------------------------------------------ }

function ChartPanelAvailable: Boolean;
begin
  Result:= FindViewHostExe <> '';
end;

procedure SetChartRecentreHandler(const pProc: TChartRecentreProc);
begin
  GRecentre:= pProc;
end;

procedure ShowChartBundle(const pBundle, pTitle: string; pMode: TChartTabMode; const pInFile: string);
var
  NTA: INTAServices;
begin
  if not Supports(BorlandIDEServices, INTAServices, NTA) then
  begin
    OpenInBrowser(BundleIndexHtml(pBundle));
    Exit;
  end;
  if not GChartRegistered then
  begin
    if GChartWatch = nil then GChartWatch:= TChartFormWatch.Create(nil);
    if GChartDockable = nil then GChartDockable:= TDragLintChartDockable.Create;
    NTA.RegisterDockableForm(GChartDockable);
    GChartRegistered:= True;
  end;
  if GChartForm = nil then
  begin
    GChartForm:= NTA.CreateDockableForm(GChartDockable);
    if GChartForm <> nil then GChartForm.FreeNotification(GChartWatch);
  end;
  if GChartForm <> nil then
  begin
    if GChartForm.WindowState = wsMinimized then GChartForm.WindowState:= wsNormal;
    GChartForm.Show;
  end;
  if GChartFrame = nil then
  begin
    DebugLog(LOG_PREFIX + 'no chart frame after CreateDockableForm; opened in the browser');
    OpenInBrowser(BundleIndexHtml(pBundle));
    Exit;
  end;
  GChartFrame.ShowBundle(pBundle, pTitle, pMode, pInFile);
end;

procedure UnregisterDragLintChart;
var
  NTA: INTAServices;
begin
  if GChartRegistered and (GChartDockable <> nil) and Supports(BorlandIDEServices, INTAServices, NTA) then
  begin
    try
      NTA.UnregisterDockableForm(GChartDockable);
    except
      { the IDE is tearing down; nothing left to unregister from }
    end;
  end;
  GChartRegistered:= False;
  GChartForm:= nil;  { owned and freed by the IDE (the frame's destructor kills the host) }
  GChartDockable:= nil;
  GRecentre:= nil;
  FreeAndNil(GChartWatch);
end;

initialization

finalization
  UnregisterDragLintChart;

end.
