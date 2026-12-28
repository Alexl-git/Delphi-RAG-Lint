unit DragLint.Plugin.ChartFrame;

{ drag-lint 1.60 (PLAN-160 item 2, G77 plan S2 items 2-4) -- the dockable "drag-lint Chart" window of the IDE plugin.

  WHAT IT DOES. An `ask` answer from the drag-lint > Reports menu opens here instead of the browser. The window hosts
  drag-lint-view.exe (lane VIEWHOST, a Win64 WebView2 host) as a child window through TChartView (DragLint.Plugin.ChartView,
  2.7: tabs, status line, browser fallback; dl-console.exe uses the same class) and TChartHostPanel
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
  /// <summary>Answers a click in a page about code maps.</summary>
  /// <param name="pPage">The page on screen.</param>
  /// <param name="pEvent">The click.</param>
  TChartCodeMapProc = reference to procedure(const pPage: string; const pEvent: TChartEvent);

  /// <summary>Runs "Replace this font..." of a font-report page.</summary>
  /// <param name="pPage">The page on screen.</param>
  /// <param name="pFont">The font.</param>
  TChartFontChosenProc = reference to procedure(const pPage, pFont: string);
  /// <summary>Follows a link of a font page to a form file.</summary>
  /// <param name="pPage">The page on screen.</param>
  /// <param name="pFile">The file of the link.</param>
  /// <param name="pLine">Its line, from 1.</param>
  /// <returns>False = the file opens as text.</returns>
  TChartFontPlaceProc = reference to function(const pPage, pFile: string; pLine: Integer): Boolean;
  /// <summary>Runs "Replace selected" of a font-replace page.</summary>
  /// <param name="pPage">The page on screen.</param>
  /// <param name="pPlan">The plan it shows.</param>
  /// <param name="pIds">The ids of the ticked places.</param>
  TChartFontPlacesProc = reference to procedure(const pPage, pPlan: string; const pIds: TArray<string>);
  /// <summary>Runs "Write these changes..." of a form-realign page.</summary>
  /// <param name="pPage">The page on screen.</param>
  TChartFormWriteProc = reference to procedure(const pPage: string);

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

/// <summary>Sets the handlers of the two font pages (DragLint.Plugin.FontReportIde sets them).</summary>
/// <param name="pChosen">"Replace this font..."; nil = the click does nothing.</param>
/// <param name="pPlaces">"Replace selected"; nil = the click does nothing.</param>
/// <param name="pPlace">A link to a form file; nil = it opens as text.</param>
procedure SetChartFontHandlers(const pChosen: TChartFontChosenProc; const pPlaces: TChartFontPlacesProc; const pPlace: TChartFontPlaceProc);

/// <summary>Sets the handlers of the Form Check pages (DragLint.Plugin.FormCheckIde sets them).</summary>
/// <param name="pWrite">"Write these changes..."; nil = the click does nothing.</param>
/// <param name="pPlace">A link to a form file, asked after the one of the font pages; nil = it opens as text.</param>
procedure SetChartFormHandlers(const pWrite: TChartFormWriteProc; const pPlace: TChartFontPlaceProc);

/// <summary>Sets the handler of the pages about code maps (DragLint.Plugin.CodeMapsIde sets it).</summary>
/// <param name="pProc">The handler; nil = the clicks do nothing.</param>
procedure SetChartCodeMapHandler(const pProc: TChartCodeMapProc);

/// <summary>Unregisters the dockable form and forgets it. Idempotent; the IDE frees the window, whose frame kills
/// the host.</summary>
procedure UnregisterDragLintChart;

implementation

uses
  Winapi.Windows
  , System.SysUtils
  , System.Types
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
  , DragLint.Plugin.ChartPlace
  , DragLint.Plugin.ChartView
  , DragLint.Plugin.ExeResolver
  , DragLint.Plugin.LspClient
  ;

{$R *.dfm}

type
  TDragLintChartFrame = class(TCustomFrame)
  private
    FView: TChartView;
    FInFile: string;
    procedure OpenSource(const pFile: string; pLine: Integer);
    procedure Recentre(const pQuestion, pTarget: string);
    procedure FontChosen(const pFont: string);
    procedure FontPlaces(const pPlan: string; const pIds: TArray<string>);
    procedure RealignForms(pSender: TObject);
    procedure CodeMapClick(const pEvent: TChartEvent);
  protected
    procedure Resize; override;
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

var
  GChartDockable: INTACustomDockableForm = nil;
  GChartForm: TCustomForm = nil;
  GChartPlaced: Boolean = False;  { the form has the size it opens with; only from then on its size is the user's }
  GChartRestored: Boolean = False;  { the desktop layout of the IDE placed the form }
  GChartBounds: TRect;
  GChartRegistered: Boolean = False;
  GChartWatch: TChartFormWatch = nil;
  GChartFrame: TDragLintChartFrame = nil;  // dl:ok global-form-variable@764f -- a weak pointer to the IDE-owned frame, set and cleared by the frame itself
  GRecentre: TChartRecentreProc = nil;
  GFontChosen: TChartFontChosenProc = nil;
  GFontPlaces: TChartFontPlacesProc = nil;
  GFontPlace: TChartFontPlaceProc = nil;
  GFormWrite: TChartFormWriteProc = nil;
  GFormPlace: TChartFontPlaceProc = nil;
  GCodeMap: TChartCodeMapProc = nil;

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

{ ---- frame ----------------------------------------------------------------- }

constructor TDragLintChartFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FView:= TChartView.Create(Self);
  FView.Parent:= Self;
  FView.Align:= alClient;
  FView.Status:= 'Ask a question from drag-lint > Reports; its chart opens here.';
  FView.OnFindHost:= FindViewHostExe;
  FView.OnOpenSource:= OpenSource;
  FView.OnRecentre:= Recentre;
  FView.OnChooseFont:= FontChosen;
  FView.OnReplaceFonts:= FontPlaces;
  FView.OnRealignForms:= RealignForms;
  FView.OnCodeMap:= CodeMapClick;
  FView.OnLog:=
    procedure(const pText: string)
    begin
      DebugLog(LOG_PREFIX + pText);
    end;
  GChartFrame:= Self;
end;

destructor TDragLintChartFrame.Destroy;
begin
  if GChartFrame = Self then GChartFrame:= nil;
  SaveChartBounds(ChartPlaceKey, GChartBounds);
  GChartPlaced:= False;
  inherited Destroy;  { frees FView, which ends the viewer }
end;

{ Is the chart form a window of its own: not docked, not maximized, not minimized? }
function ChartFloats: Boolean;
begin
  Result:= (GChartForm <> nil) and (GChartForm.HostDockSite = nil) and (GChartForm.Parent = nil) and (GChartForm.WindowState = wsNormal);
end;

procedure TDragLintChartFrame.Resize;
begin
  inherited Resize;
  if GChartPlaced and ChartFloats then GChartBounds:= GChartForm.BoundsRect;
end;

{ The first showing of the form: a place inside the monitor of the IDE, unless the form is docked or the IDE placed it. }
procedure PlaceChartForm;
begin
  if GChartPlaced then Exit;
  if ChartFloats and not GChartRestored then
  begin
    GChartBounds:= ChartWindowBounds(LoadChartBoundsOrOld(ChartPlaceKey, OLD_CHART_PLACE_KEY), Screen.MonitorFromWindow(Application.MainFormHandle).WorkareaRect);
    GChartForm.BoundsRect:= GChartBounds;
  end;
  GChartPlaced:= True;
end;

procedure TDragLintChartFrame.ShowBundle(const pBundle, pTitle: string; pMode: TChartTabMode; const pInFile: string);
begin
  if pInFile <> '' then FInFile:= pInFile;
  FView.ShowBundle(pBundle, pTitle, pMode);
end;

procedure TDragLintChartFrame.OpenSource(const pFile: string; pLine: Integer);
begin
  if Assigned(GFontPlace) and GFontPlace(FView.ShownPage, pFile, pLine) then Exit;
  if Assigned(GFormPlace) and GFormPlace(FView.ShownPage, pFile, pLine) then Exit;
  if not SendOpenSource(pFile, pLine) then
    DebugLog(Format(LOG_PREFIX + 'open %s:%d not delivered (open-source pipe not listening?)', [pFile, pLine]));
end;

procedure TDragLintChartFrame.RealignForms(pSender: TObject);
begin
  if Assigned(GFormWrite) then GFormWrite(FView.ShownPage);
end;

procedure TDragLintChartFrame.CodeMapClick(const pEvent: TChartEvent);
begin
  if Assigned(GCodeMap) then GCodeMap(FView.ShownPage, pEvent);
end;

procedure TDragLintChartFrame.Recentre(const pQuestion, pTarget: string);
begin
  if Assigned(GRecentre) then GRecentre(pQuestion, pTarget, FInFile);
end;

procedure TDragLintChartFrame.FontChosen(const pFont: string);
begin
  if Assigned(GFontChosen) then GFontChosen(FView.ShownPage, pFont);
end;

procedure TDragLintChartFrame.FontPlaces(const pPlan: string; const pIds: TArray<string>);
begin
  if Assigned(GFontPlaces) then GFontPlaces(FView.ShownPage, pPlan, pIds);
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

procedure TDragLintChartDockable.FrameCreated(AFrame: TCustomFrame);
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

procedure TDragLintChartDockable.CustomizePopupMenu(APopupMenu: TPopupMenu);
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

procedure TDragLintChartDockable.CustomizeToolBar(AToolBar: TToolBar);
begin
end;

procedure TDragLintChartDockable.SaveWindowState(ADesktop: TCustomIniFile; const ASection: string; AIsProject: Boolean);
begin
end;

procedure TDragLintChartDockable.LoadWindowState(ADesktop: TCustomIniFile; const ASection: string);
begin
  GChartRestored:= True;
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

procedure SetChartFontHandlers(const pChosen: TChartFontChosenProc; const pPlaces: TChartFontPlacesProc; const pPlace: TChartFontPlaceProc);
begin
  GFontPlace:= pPlace;
  GFontChosen:= pChosen;
  GFontPlaces:= pPlaces;
end;

procedure SetChartFormHandlers(const pWrite: TChartFormWriteProc; const pPlace: TChartFontPlaceProc);
begin
  GFormWrite:= pWrite;
  GFormPlace:= pPlace;
end;

procedure SetChartCodeMapHandler(const pProc: TChartCodeMapProc);
begin
  GCodeMap:= pProc;
end;

procedure ShowChartBundle(const pBundle, pTitle: string; pMode: TChartTabMode; const pInFile: string);
var
  NTA: INTAServices;
begin
  if not Supports(BorlandIDEServices, INTAServices, NTA) then
  begin
    OpenPageInBrowser(BundleIndexHtml(pBundle));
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
    PlaceChartForm;
    GChartForm.Show;
  end;
  if GChartFrame = nil then
  begin
    DebugLog(LOG_PREFIX + 'no chart frame after CreateDockableForm; opened in the browser');
    OpenPageInBrowser(BundleIndexHtml(pBundle));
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
  GFontChosen:= nil;
  GFontPlaces:= nil;
  GFormWrite:= nil;
  GFormPlace:= nil;
  GCodeMap:= nil;
  FreeAndNil(GChartWatch);
end;

initialization

finalization
  UnregisterDragLintChart;

end.
