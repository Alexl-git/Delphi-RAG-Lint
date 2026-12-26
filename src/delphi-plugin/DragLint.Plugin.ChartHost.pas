unit DragLint.Plugin.ChartHost;

{ drag-lint 1.60 (PLAN-160 item 2, lane CHARTFRAME) -- the IDE-free half of the "drag-lint Chart" panel.

  The panel shows `drag-lint ask` bundles in drag-lint-view.exe (lane VIEWHOST), a Win64 WebView2 host that runs as
  its own process and docks its window into a window of ours. This unit holds everything about that host that does
  not need ToolsAPI, so a console test can drive it against a stub host and against the real host:

    * the command line and exit codes (CONTRACTS.md section 2);
    * the BUNDLE line of a `--plain` ask answer;
    * the WM_COPYDATA bridge of section 2.1 (VIEWHOST's DRagLint.ViewHost.Bridge, accepted 2026-11-29): one dwData
      both ways, UTF-8 JSON; host -> plugin = every page message verbatim (open, recentre, tab, close, ready), the
      cancelled draglint: links of old bundles, and host events (attached, loaded, navfail, error); plugin -> host =
      navigate, back, forward, post (a message for the page) and close;
    * TChartTabs: the tab list. The host has ONE WebView, so the plugin owns the tabs (Q-G77-5, tabs in one viewer
      process) and draws them through the page's own tab strip (a "tabs" message posted to the page, spec 10.2); a tab
      switch is a navigate, a recentre navigates the active tab;
    * TChartHostPanel, the window the host docks into: launch (suspended, job-assigned, then resumed, so the WebView2
      child processes are in the kill-on-close job too), dock on the host's "attached" message, messages queued
      until then, host-exit detection, close-then-kill.

  DragLint.Plugin.ChartFrame is the ToolsAPI half (dockable form, IDE open, browser fallback). }

interface

uses
  Winapi.Windows
  , Winapi.Messages
  , System.SysUtils
  , System.Classes
  , System.Generics.Collections
  , Vcl.Controls
  , Vcl.ExtCtrls
  ;

const
  /// <summary>File name of the viewer host (lane VIEWHOST).</summary>
  VIEW_HOST_EXE = 'drag-lint-view.exe';
  /// <summary>COPYDATASTRUCT.dwData of every bridge message, both directions ('DLV1'; CONTRACTS.md 2.1).</summary>
  VIEW_COPYDATA_ID = $31564C44;
  /// <summary>Version of the JSON messages ("v").</summary>
  VIEW_MSG_VERSION = 1;
  /// <summary>Host exit code: closed normally, or the parent process is gone.</summary>
  VIEW_HOST_EXIT_CLOSED = 0;
  /// <summary>Host exit code of the FRAME skeleton ("not implemented").</summary>
  VIEW_HOST_EXIT_NOT_IMPLEMENTED = 1;
  /// <summary>Host exit code: usage (unknown / repeated / missing flag, bad number, bundle missing).</summary>
  VIEW_HOST_EXIT_USAGE = 2;
  /// <summary>Host exit code: the WebView2 runtime or WebView2Loader.dll is missing.</summary>
  VIEW_HOST_EXIT_NO_WEBVIEW2 = 3;
  /// <summary>Host exit code: the WebView2 runtime is installed but did not start; an "error" event with the reason came before.</summary>
  VIEW_HOST_EXIT_WEBVIEW_FAILED = 4;
  /// <summary>Pseudo exit code the panel reports when the host ran but never docked (it is then killed).</summary>
  VIEW_HOST_EXIT_EMBED_TIMEOUT = Cardinal($FFFFFFFE);
  /// <summary>The page file of a bundle folder.</summary>
  BUNDLE_INDEX_HTML = 'index.html';
  /// <summary>Most tabs the panel keeps; a new tab beyond it drops the oldest tab that is not active.</summary>
  MAX_CHART_TABS = 20;
  /// <summary>Private message the panel posts to itself to raise OnChartEvent outside the host's SendMessage.</summary>
  WM_CHART_EVENT = WM_APP + $1C6;
  /// <summary>Private message the panel posts to its new window to raise OnWindowRecreated once it exists.</summary>
  WM_CHART_RECREATED = WM_APP + $1C7;

type
  /// <summary>What a host exit code means for the panel.</summary>
  TViewHostExit = (vheClosed, vheNotImplemented, vheUsage, vheNoWebView2, vheWebViewFailed, vheEmbedTimeout, vheOther);

  /// <summary>Where a bundle opens: a new tab (a menu click), or the active tab (a recentre: a navigation, kept in
  /// the WebView2 history so back returns to the chart before).</summary>
  TChartTabMode = (ctmNew, ctmCurrent);

  /// <summary>Kind of a host -> plugin message.</summary>
  TChartEventKind = (cekNone, cekOpen, cekRecentre, cekTab, cekCloseTab, cekReady, cekAttached, cekLoaded,
    cekNavFail, cekHostError, cekReplaceFonts, cekChooseFont,
    cekCodeMap);

  /// <summary>One host -> plugin message, decoded.</summary>
  TChartEvent = record
    /// <summary>The kind; cekNone on a record that was not decoded.</summary>
    Kind: TChartEventKind;
    /// <summary>cekOpen: the source file (from "open", or the file= of a draglint://open link).</summary>
    FileName: string;
    /// <summary>cekOpen: the 1-based line.</summary>
    Line: Integer;
    /// <summary>cekRecentre: the ask question id (e.g. 'butterfly').</summary>
    Question: string;
    /// <summary>cekRecentre: the new --target (a qualified name).</summary>
    Target: string;
    /// <summary>cekTab / cekCloseTab: the tab id the page names.</summary>
    Id: string;
    /// <summary>cekAttached: the host window.</summary>
    Hwnd: NativeUInt;
    /// <summary>cekAttached: the host process id.</summary>
    Pid: Cardinal;
    /// <summary>cekLoaded / cekNavFail: the URL; cekReady: the page's bundle (its title); cekHostError: the text.</summary>
    Text: string;
    /// <summary>cekNavFail: the WebView2 status.</summary>
    Status: Integer;
    /// <summary>cekCodeMap: the map the page shows; empty for the page that lists the maps.</summary>
    Map: string;
    /// <summary>cekCodeMap: the step (a word of CODE_MAP_STEPS, or list); its text is in Text.</summary>
    Step: string;
    /// <summary>cekCodeMap: the node, or the map to open.</summary>
    Node: string;
    /// <summary>cekReplaceFonts: the plan the page shows.</summary>
    Plan: string;
    /// <summary>cekReplaceFonts: the ids of the ticked places.</summary>
    Ids: TArray<string>;
    /// <summary>cekChooseFont: the font of a font-report page the user wants to replace.</summary>
    Font: string;
  end;

  /// <summary>One tab of the panel.</summary>
  TChartTab = record
    /// <summary>The tab id the page sends back ('t1', 't2', ...).</summary>
    Id: string;
    /// <summary>The bundle the tab shows now (a recentre replaces it).</summary>
    Bundle: string;
    /// <summary>The tab title.</summary>
    Title: string;
  end;

  /// <summary>The panel's tab list: the host has one WebView, so the plugin owns the tabs and tells the page.</summary>
  /// <remarks>Not thread-safe; main thread only. Ids are never reused within one instance.</remarks>
  TChartTabs = class
  private
    FTabs: TList<TChartTab>;
    FActiveId: string;
    FNextId: Integer;
    function IndexOf(const pId: string): Integer;
  public
    /// <summary>Constructor: creates an empty tab list.</summary>
    constructor Create;
    /// <summary>Frees the list.</summary>
    destructor Destroy; override;
    /// <summary>Adds a tab and makes it active; beyond MAX_CHART_TABS the oldest inactive tab is dropped.</summary>
    /// <param name="pBundle">The bundle folder or .html file.</param>
    /// <param name="pTitle">The tab title.</param>
    /// <returns>The new tab's id.</returns>
    function Add(const pBundle, pTitle: string): string;
    /// <summary>Points the active tab at a new bundle (a recentre); adds a tab when there is none.</summary>
    /// <param name="pBundle">The new bundle.</param>
    /// <param name="pTitle">The new title.</param>
    procedure ReplaceActive(const pBundle, pTitle: string);
    /// <summary>Makes a tab active.</summary>
    /// <param name="pId">The tab id.</param>
    /// <param name="pBundle">Its bundle; '' when the result is False.</param>
    /// <returns>False for an unknown id.</returns>
    function Activate(const pId: string; out pBundle: string): Boolean;
    /// <summary>Closes a tab; closing the active tab activates its left neighbour, else its right one.</summary>
    /// <param name="pId">The tab id.</param>
    /// <param name="pNewActiveBundle">The bundle now to show when the active tab was closed and another is left;
    /// '' when the active tab did not change or no tab is left.</param>
    /// <returns>False for an unknown id.</returns>
    function Close(const pId: string; out pNewActiveBundle: string): Boolean;
    /// <summary>Makes active the tab whose bundle page is the given file: URL (after back / forward).</summary>
    /// <param name="pUrl">A file:/// URL from the host's "loaded" event.</param>
    /// <returns>True when a tab matched (and is now active).</returns>
    function ActivateByUrl(const pUrl: string): Boolean;
    /// <summary>The page's tab-strip message: {"v":1,"kind":"tabs","tabs":[{"id","title"}],"active":id}.</summary>
    /// <returns>One JSON object.</returns>
    function TabsJson: string;
    /// <summary>Number of tabs.</summary>
    /// <returns>How many tabs the list holds (0 .. MAX_CHART_TABS).</returns>
    function Count: Integer;
    /// <summary>Id of the active tab, '' when there is none.</summary>
    property ActiveId: string read FActiveId;
  end;

  /// <summary>Raised on a decoded host message other than "attached" (which the panel handles itself).</summary>
  TChartEventHandler = procedure(Sender: TObject; const pEvent: TChartEvent) of object;
  /// <summary>Raised once when the host process is gone (or was killed for not docking).</summary>
  TChartHostExitHandler = procedure(Sender: TObject; pExitCode: Cardinal) of object;

  /// <summary>State of the panel's host process.</summary>
  TChartHostState = (chsIdle, chsStarting, chsEmbedded);

  /// <summary>The window drag-lint-view.exe docks into, and the owner of that process.</summary>
  /// <remarks>Main thread only. One host process per panel. Destroying the panel closes the host (then kills it),
  /// and the job object kills it if the IDE dies first, so no host outlives its panel. A message is accepted only
  /// from a window of the host's own process.</remarks>
  TChartHostPanel = class(TCustomPanel)  // dl:ok high-response@4467 -- one owner of one child process: launch, poll, dock, send, receive, close
  private
    FProcInfo: TProcessInformation;
    FHasProc: Boolean;
    FHostWindow: HWND;
    FState: TChartHostState;
    FPollTimer: TTimer;
    FStartTick: UInt64;
    FEmbedTimeoutMs: Cardinal;
    FPending: TStringList;
    FEvents: TList<TChartEvent>;
    FLastLaunchError: Cardinal;
    FLastHostError: string;
    FOnChartEvent: TChartEventHandler;
    FOnHostExit: TChartHostExitHandler;
    FOnEmbedded: TNotifyEvent;
    FOnWindowRecreated: TNotifyEvent;
    FRecreatePending: Boolean;
    procedure HandlePoll(Sender: TObject);
    procedure Docked(pHostWindow: HWND);
    procedure CloseProcHandles;
    function IsHostWindow(pWnd: HWND): Boolean;
    function SendNow(const pJson: string): Boolean;
    procedure WMCopyData(var pMsg: TWMCopyData); message WM_COPYDATA;
    procedure WMChartEvent(var pMsg: TMessage); message WM_CHART_EVENT;
    procedure WMDestroy(var pMsg: TWMDestroy); message WM_DESTROY;
    procedure WMChartRecreated(var pMsg: TMessage); message WM_CHART_RECREATED;
    procedure WindowLost;
  protected
    /// <summary>Ends the host while both windows still exist (a parent window's destruction would take the host's
    /// child window down first, so the close command could not arrive). Also on a recreate or re-parent: the host
    /// docked into THIS window and watches it, so it cannot outlive it; CreateWnd then asks for a relaunch.</summary>
    procedure DestroyWnd; override;
    /// <summary>Creates the window; when a running host was ended with the previous window, posts the request that
    /// raises OnWindowRecreated once this window is fully set up.</summary>
    procedure CreateWnd; override;
  public
    /// <summary>Creates an idle panel (no host yet).</summary>
    /// <param name="AOwner">The owner component; it frees the panel (and so ends the host).</param>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Ends the host, if any, then frees the panel.</summary>
    destructor Destroy; override;
    /// <summary>Starts the host for a first bundle, docked into this panel.</summary>
    /// <param name="pExe">Absolute path of drag-lint-view.exe (or a stub host in tests).</param>
    /// <param name="pBundle">The first bundle: a folder holding index.html, or an .html file.</param>
    /// <param name="pParentPid">The process the host watches (the IDE); 0 = no --parent-pid watch.</param>
    /// <returns>True when the process started; False with LastLaunchError set otherwise. A host already running is
    /// ended first.</returns>
    /// <remarks>The process is created suspended, assigned to the drag-lint kill-on-close job, then resumed. The
    /// panel is docked when the host sends {"kind":"host","event":"attached"} (or, as a fallback, when a window of
    /// the host process appears as a child of the panel); OnEmbedded fires once then.</remarks>
    function Launch(const pExe, pBundle: string; pParentPid: Cardinal): Boolean;
    /// <summary>Sends one plugin -> host message, queued while the host is starting.</summary>
    /// <param name="pJson">A message from EncodeNavigate / EncodeHostCommand / EncodePagePost.</param>
    /// <returns>True when sent and taken, or queued; False when no host runs or it refused the message.</returns>
    function Send(const pJson: string): Boolean;
    /// <summary>Ends the host: a close command, up to 1.5 s for it to exit, then TerminateProcess. Idempotent; fires
    /// no OnHostExit.</summary>
    procedure KillHost;
    /// <summary>Process id of the running host.</summary>
    /// <returns>The pid, 0 when no host runs.</returns>
    function HostProcessId: Cardinal;
    /// <summary>The host's window (a child of this panel), 0 until docked.</summary>
    property HostWindow: HWND read FHostWindow;
    /// <summary>Idle, starting (launched, not docked yet) or embedded.</summary>
    property State: TChartHostState read FState;
    /// <summary>GetLastError of the last failed Launch.</summary>
    property LastLaunchError: Cardinal read FLastLaunchError;
    /// <summary>The text of the last "error" event of the current or last host; '' when it sent none. Launch clears it.</summary>
    property LastHostError: string read FLastHostError;
    /// <summary>How long a started host may take to dock before it is killed (default 15000 ms).</summary>
    property EmbedTimeoutMs: Cardinal read FEmbedTimeoutMs write FEmbedTimeoutMs;
    /// <summary>A decoded host message (open, recentre, tab, close, ready, loaded, navfail, error).</summary>
    property OnChartEvent: TChartEventHandler read FOnChartEvent write FOnChartEvent;
    /// <summary>The host process ended (its exit code), or was killed for not docking (VIEW_HOST_EXIT_EMBED_TIMEOUT).
    /// Not raised by KillHost or Destroy.</summary>
    property OnHostExit: TChartHostExitHandler read FOnHostExit write FOnHostExit;
    /// <summary>The host docked into the panel.</summary>
    property OnEmbedded: TNotifyEvent read FOnEmbedded write FOnEmbedded;
    /// <summary>The panel's window was destroyed while a host ran (RecreateWnd, a dock / undock that re-parents the
    /// panel, a style change) and now exists again. That host was closed with the old window (no OnHostExit); the
    /// handler starts a new one with Launch, on the bundle it wants shown.</summary>
    /// <remarks>Raised once per lost host, from a message posted to the new window, so the handler may call Launch.
    /// Not raised after KillHost or while the panel is being destroyed.</remarks>
    property OnWindowRecreated: TNotifyEvent read FOnWindowRecreated write FOnWindowRecreated;
  end;

/// <summary>The host command line of CONTRACTS.md section 2.</summary>
/// <param name="pExe">Absolute path of the host exe.</param>
/// <param name="pParentHwnd">The window the host docks into.</param>
/// <param name="pParentPid">The process the host watches; 0 omits --parent-pid.</param>
/// <param name="pBundle">The bundle folder or .html file; a trailing backslash is dropped, so the closing quote is
/// not escaped.</param>
/// <returns>"exe" --parent-hwnd N [--parent-pid P] --bundle "path".</returns>
function BuildViewHostCmdLine(const pExe: string; pParentHwnd: NativeUInt; pParentPid: Cardinal;  // dl:ok unused-public-symbol@e3ba -- public for the DUnitX suite tests\chartframe
  const pBundle: string): string;

/// <summary>The bundle folder of a `drag-lint ask --plain` answer.</summary>
/// <param name="pOutput">The captured output of the ask run.</param>
/// <returns>The value of the first line that reads "BUNDLE &lt;dir&gt;" (leading blanks allowed), trimmed; '' when
/// there is none.</returns>
function ParseAskBundleDir(const pOutput: string): string;

/// <summary>The page a bundle opens with.</summary>
/// <param name="pBundle">A bundle folder, or an .html file.</param>
/// <returns>An .html path unchanged; a folder + index.html; '' for ''.</returns>
function BundleIndexHtml(const pBundle: string): string;

/// <summary>The local path of a file: URL.</summary>
/// <param name="pUrl">e.g. file:///C:/T/ask/x/index.html (percent-escapes allowed).</param>
/// <returns>C:\T\ask\x\index.html; '' for anything that is not a file: URL.</returns>
function FileUrlToPath(const pUrl: string): string;  // dl:ok unused-public-symbol@cd58 -- public for the DUnitX suite tests\chartframe

/// <summary>Plugin -> host: open another bundle in the WebView (its history grows).</summary>
/// <param name="pBundle">The bundle folder or .html file.</param>
/// <returns>{"v":1,"kind":"navigate","bundle":..}.</returns>
function EncodeNavigate(const pBundle: string): string;

/// <summary>Plugin -> host: a command without arguments.</summary>
/// <param name="pKind">'back', 'forward' or 'close'.</param>
/// <returns>{"v":1,"kind":pKind}.</returns>
function EncodeHostCommand(const pKind: string): string;  // dl:ok unused-public-symbol@6fcd -- public for the DUnitX suite tests\chartframe

/// <summary>Plugin -> host: a message the host hands to the page (PostWebMessageAsJson).</summary>
/// <param name="pPageJson">The page message, one JSON object (e.g. TChartTabs.TabsJson).</param>
/// <returns>{"v":1,"kind":"post","message":{..}}; '' when pPageJson is not a JSON object.</returns>
function EncodePagePost(const pPageJson: string): string;

/// <summary>Host -> plugin, the reference encoder (the stub host in tests\chartframe uses it).</summary>
/// <param name="pEvent">cekOpen, cekRecentre, cekTab, cekCloseTab, cekReady or cekAttached.</param>
/// <returns>The message the page or the host would send; '' for a kind it does not encode.</returns>
function EncodeChartEvent(const pEvent: TChartEvent): string;  // dl:ok unused-public-symbol@12d5 -- public for the DUnitX suite tests\chartframe and its stub host

/// <summary>Decodes one host -> plugin message.</summary>
/// <param name="pJson">The message text.</param>
/// <param name="pEvent">The event; Default(TChartEvent) when the result is False.</param>
/// <returns>True for v = 1 and one of: "open" (non-empty file, integer line &gt;= 1); "recentre" (question and
/// target); "link" with a draglint://open?file=..&amp;line=.. uri (-> cekOpen); "tab" / "close" with an id; "ready"; "replace-fonts" (plan and ids); "choose-font" (font);
/// "codemap" with a step; "host" with event attached (hwnd &gt; 0), loaded, navfail or error. Anything else is False.</returns>
function DecodeChartEvent(const pJson: string; out pEvent: TChartEvent): Boolean;  // dl:ok unused-public-symbol@9202 -- public for the DUnitX suite tests\chartframe

/// <summary>Classifies a host exit code.</summary>
/// <param name="pExitCode">The process exit code, or VIEW_HOST_EXIT_EMBED_TIMEOUT.</param>
/// <returns>0 vheClosed, 1 vheNotImplemented, 2 vheUsage, 3 vheNoWebView2, 4 vheWebViewFailed, the timeout code vheEmbedTimeout,
/// anything else vheOther.</returns>
function ClassifyViewHostExit(pExitCode: Cardinal): TViewHostExit;

/// <summary>Whether a host exit means "show this chart in the default browser instead".</summary>
/// <param name="pKind">The classified exit.</param>
/// <returns>False for vheClosed; True for every failure.</returns>
function ViewHostExitFallsBack(pKind: TViewHostExit): Boolean;

/// <summary>Whether a host with this exit never showed a page although it may have docked (WebView2 starts after docking).</summary>
/// <param name="pKind">The classified exit.</param>
/// <returns>True for vheNoWebView2 and vheWebViewFailed.</returns>
function ViewHostShowedNoPage(pKind: TViewHostExit): Boolean;

/// <summary>The panel's status text for a host that ended before it showed its chart.</summary>
/// <param name="pExitCode">The process exit code.</param>
/// <param name="pReason">The viewer's own reason (TChartHostPanel.LastHostError); '' when it gave none.</param>
/// <returns>What happened, what to do, and that the chart opened in the browser. vheNoWebView2 says to install the Microsoft Edge
/// WebView2 Runtime. pReason is added for vheNoWebView2 and vheWebViewFailed only: an earlier refused command is no reason for
/// another exit.</returns>
function ViewHostExitMessage(pExitCode: Cardinal; const pReason: string = ''): string;

/// <summary>The panel's status text for a host that ended after it had shown a chart.</summary>
/// <param name="pExitCode">The process exit code.</param>
/// <returns>That the viewer was closed (0) or stopped unexpectedly (with the code), and that the next chart starts it again.</returns>
function ViewHostEndedMessage(pExitCode: Cardinal): string;

/// <summary>The one-line message of the plugin's open-source pipe (DragLint.Plugin.OpenSourceServer).</summary>
/// <param name="pFile">Absolute source file.</param>
/// <param name="pLine">1-based line.</param>
/// <returns>file + TAB + line + LF; '' when the file is empty or holds a TAB, CR or LF, or the line is below 1.</returns>
function OpenSourceMessage(const pFile: string; pLine: Integer): string;  // dl:ok unused-public-symbol@92ef -- public for the DUnitX suite tests\chartframe

/// <summary>Sends one message to the plugin's own open-source pipe, the IDE's existing open-at-line path (it gates the
/// path with IsOpenableSourcePath and opens on the main thread).</summary>
/// <param name="pFile">Absolute source file.</param>
/// <param name="pLine">1-based line.</param>
/// <returns>True when the message was written.</returns>
/// <remarks>No reply is awaited, so calling it on the main thread cannot deadlock the listener's main-thread
/// open.</remarks>
function SendOpenSource(const pFile: string; pLine: Integer): Boolean;

implementation

uses
  System.JSON
  , System.StrUtils
  , System.NetEncoding
  , DRagLint.Core.JobObject
  , DragLint.Plugin.ThemeHook
  ;

const
  BUNDLE_PREFIX = 'BUNDLE ';
  FILE_URL_PREFIX = 'file:///';
  DRAGLINT_OPEN_PREFIX = 'draglint://open?';
  JSON_V = 'v';
  JSON_KIND = 'kind';
  { DragLint.Plugin.OpenSourceServer.OPEN_SOURCE_PIPE_NAME -- the wire contract of that pipe; the listener lives in
    the same plugin, so the two copies cannot ship apart }
  OPEN_SOURCE_PIPE = '\\.\pipe\drag-lint-open-source';
  PIPE_WAIT_MS = 1000;
  POLL_MS = 150;
  DEFAULT_EMBED_TIMEOUT_MS = 15000;
  SEND_TIMEOUT_MS = 2000;
  CLOSE_WAIT_MS = 1500;
  KILL_WAIT_MS = 2000;
  MAX_EVENT_BYTES = 64 * 1024;
  TAB_ID_PREFIX = 't';

function CopyDataText(pCds: PCopyDataStruct): string;
var
  B: TBytes;
begin
  SetLength(B, pCds.cbData);
  if pCds.cbData > 0 then Move(pCds.lpData^, B[0], pCds.cbData);
  Result:= TEncoding.UTF8.GetString(B);
end;

function NewMessage(const pKind: string): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair(JSON_V, TJSONNumber.Create(VIEW_MSG_VERSION));
  Result.AddPair(JSON_KIND, pKind);
end;

function ToJsonAndFree(pObj: TJSONObject): string;
begin
  try
    Result:= pObj.ToJSON;
  finally
    pObj.Free;  // dl:ok free-of-parameter@02a9 -- takes ownership by design: every caller passes a fresh object and keeps no reference
  end;
end;

function BuildViewHostCmdLine(const pExe: string; pParentHwnd: NativeUInt; pParentPid: Cardinal;
  const pBundle: string): string;
begin
  Result:= '"' + pExe + '" --parent-hwnd ' + UIntToStr(UInt64(pParentHwnd));
  if pParentPid <> 0 then Result:= Result + ' --parent-pid ' + UIntToStr(pParentPid);
  Result:= Result + ' --bundle "' + ExcludeTrailingPathDelimiter(pBundle) + '"';
end;

function ParseAskBundleDir(const pOutput: string): string;
begin
  for var Line: string in pOutput.Split([#13#10, #10]) do
  begin
    var T: string:= Line.TrimLeft;
    if T.StartsWith(BUNDLE_PREFIX) then Exit(Trim(Copy(T, Length(BUNDLE_PREFIX) + 1, MaxInt)));
  end;
  Result:= '';
end;

function BundleIndexHtml(const pBundle: string): string;
begin
  if pBundle = '' then Exit('');
  if SameText(ExtractFileExt(pBundle), '.html') then Exit(pBundle);
  Result:= IncludeTrailingPathDelimiter(pBundle) + BUNDLE_INDEX_HTML;
end;

function FileUrlToPath(const pUrl: string): string;
begin
  if not StartsText(FILE_URL_PREFIX, pUrl) then Exit('');
  Result:= TNetEncoding.URL.Decode(Copy(pUrl, Length(FILE_URL_PREFIX) + 1, MaxInt)).Replace('/', '\');
end;

function EncodeNavigate(const pBundle: string): string;
begin
  var O: TJSONObject:= NewMessage('navigate');
  O.AddPair('bundle', pBundle);
  Result:= ToJsonAndFree(O);
end;

function EncodeHostCommand(const pKind: string): string;
begin
  Result:= ToJsonAndFree(NewMessage(pKind));
end;

function EncodePagePost(const pPageJson: string): string;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pPageJson);
  if V is not TJSONObject then
  begin
    V.Free;
    Exit('');
  end;
  var O: TJSONObject:= NewMessage('post');
  O.AddPair('message', V);  { O owns V now }
  Result:= ToJsonAndFree(O);
end;

function EncodeChartEvent(const pEvent: TChartEvent): string;
var
  O: TJSONObject;
begin
  case pEvent.Kind of
    cekOpen:
      begin
        O:= NewMessage('open');
        O.AddPair('file', pEvent.FileName);
        O.AddPair('line', TJSONNumber.Create(pEvent.Line));
      end;
    cekRecentre:
      begin
        O:= NewMessage('recentre');
        O.AddPair('question', pEvent.Question);
        O.AddPair('target', pEvent.Target);
      end;
    cekTab, cekCloseTab:
      begin
        O:= NewMessage(if pEvent.Kind = cekTab then 'tab' else 'close');
        O.AddPair('id', pEvent.Id);
      end;
    cekReady:
      begin
        O:= NewMessage('ready');
        O.AddPair('bundle', pEvent.Text);
      end;
    cekAttached:
      begin
        O:= NewMessage('host');
        O.AddPair('event', 'attached');
        O.AddPair('hwnd', TJSONNumber.Create(Int64(pEvent.Hwnd)));
        O.AddPair('pid', TJSONNumber.Create(Int64(pEvent.Pid)));
      end;
  else
    Exit('');
  end;
  Result:= ToJsonAndFree(O);
end;

{ A string member, '' when absent or not a string. }
function JsonStr(pObj: TJSONObject; const pName: string): string;
begin
  var V: TJSONValue:= pObj.GetValue(pName);
  Result:= if (V is TJSONString) and (V is not TJSONNumber) then TJSONString(V).Value else '';
end;

{ A whole-number member, 0 when absent or not a whole number. }
function JsonInt64(pObj: TJSONObject; const pName: string): Int64;
var
  N: Int64;
begin
  var V: TJSONValue:= pObj.GetValue(pName);
  Result:= if (V is TJSONNumber) and TryStrToInt64(V.Value, N) then N else 0;
end;

{ draglint://open?file=<escaped>&line=<n> -> file + line; False for any other link. }
function ParseDraglintOpen(const pUri: string; out pFile: string; out pLine: Integer): Boolean;
begin
  pFile:= '';
  pLine:= 0;
  if not StartsText(DRAGLINT_OPEN_PREFIX, pUri) then Exit(False);
  for var Pair: string in Copy(pUri, Length(DRAGLINT_OPEN_PREFIX) + 1, MaxInt).Split(['&']) do
  begin
    var Eq: Integer:= Pos('=', Pair);
    if Eq = 0 then Continue;
    var Name: string:= Copy(Pair, 1, Eq - 1);
    var Value: string:= TNetEncoding.URL.Decode(Copy(Pair, Eq + 1, MaxInt));
    if SameText(Name, 'file') then pFile:= Value
    else if SameText(Name, 'line') then pLine:= StrToIntDef(Value, 0);
  end;
  Result:= (pFile <> '') and (pLine >= 1);
end;

function DecodeHostEvent(pObj: TJSONObject; var pEvent: TChartEvent): Boolean;
begin
  var Ev: string:= JsonStr(pObj, 'event');
  pEvent.Text:= JsonStr(pObj, if Ev = 'error' then 'text' else 'url');
  pEvent.Status:= Integer(JsonInt64(pObj, 'status'));
  if Ev = 'attached' then
  begin
    pEvent.Hwnd:= NativeUInt(JsonInt64(pObj, 'hwnd'));
    pEvent.Pid:= Cardinal(JsonInt64(pObj, 'pid'));
    if pEvent.Hwnd <> 0 then pEvent.Kind:= cekAttached;
  end
  else if Ev = 'loaded' then pEvent.Kind:= cekLoaded
  else if Ev = 'navfail' then pEvent.Kind:= cekNavFail
  else if Ev = 'error' then pEvent.Kind:= cekHostError;
  Result:= pEvent.Kind <> cekNone;
end;

{ The ticked places of a font-replace page; an id that is no text makes the message invalid. }
procedure DecodeReplaceFonts(pObj: TJSONObject; var pEvent: TChartEvent);
begin
  var Ids: TJSONArray;
  pEvent.Plan:= JsonStr(pObj, 'plan');
  if (pEvent.Plan = '') or not pObj.TryGetValue<TJSONArray>('ids', Ids) or (Ids.Count = 0) then Exit;
  for var Item in Ids do
  begin
    if Item is not TJSONString then Exit;
    pEvent.Ids:= pEvent.Ids + [Item.Value];
  end;
  pEvent.Kind:= cekReplaceFonts;
end;

function DecodeChartEvent(const pJson: string; out pEvent: TChartEvent): Boolean;
var
  V: TJSONValue;
  E: TChartEvent;
begin
  pEvent:= Default(TChartEvent);
  E:= Default(TChartEvent);
  V:= TJSONObject.ParseJSONValue(pJson);  { nil on text that is not JSON; it does not raise }
  try
    if (V is TJSONObject) and (JsonInt64(TJSONObject(V), JSON_V) = VIEW_MSG_VERSION) then
    begin
      var O: TJSONObject:= TJSONObject(V);
      var Kind: string:= JsonStr(O, JSON_KIND);
      E.Id:= JsonStr(O, 'id');
      if Kind = 'open' then
      begin
        E.FileName:= JsonStr(O, 'file');
        E.Line:= Integer(JsonInt64(O, 'line'));
        if (E.FileName <> '') and (E.Line >= 1) then E.Kind:= cekOpen;
      end
      else if Kind = 'link' then
      begin
        if ParseDraglintOpen(JsonStr(O, 'uri'), E.FileName, E.Line) then E.Kind:= cekOpen;
      end
      else if Kind = 'recentre' then
      begin
        E.Question:= JsonStr(O, 'question');
        E.Target:= JsonStr(O, 'target');
        if (E.Question <> '') and (E.Target <> '') then E.Kind:= cekRecentre;
      end
      else if (Kind = 'tab') and (E.Id <> '') then E.Kind:= cekTab
      else if (Kind = 'close') and (E.Id <> '') then E.Kind:= cekCloseTab
      else if Kind = 'ready' then
      begin
        E.Text:= JsonStr(O, 'bundle');
        E.Kind:= cekReady;
      end
      else if Kind = 'codemap' then
      begin
        E.Map:= JsonStr(O, 'map');
        E.Step:= JsonStr(O, 'step');
        E.Node:= JsonStr(O, 'name');
        E.Text:= JsonStr(O, 'text');
        if E.Step <> '' then E.Kind:= cekCodeMap;
      end
      else if Kind = 'replace-fonts' then DecodeReplaceFonts(O, E)
      else if Kind = 'choose-font' then
      begin
        E.Font:= JsonStr(O, 'font');
        if E.Font <> '' then E.Kind:= cekChooseFont;
      end
      else if Kind = 'host' then DecodeHostEvent(O, E);
    end;
  finally
    V.Free;
  end;
  Result:= E.Kind <> cekNone;
  if Result then pEvent:= E;
end;

function ClassifyViewHostExit(pExitCode: Cardinal): TViewHostExit;
begin
  case pExitCode of
    VIEW_HOST_EXIT_CLOSED: Result:= vheClosed;
    VIEW_HOST_EXIT_NOT_IMPLEMENTED: Result:= vheNotImplemented;
    VIEW_HOST_EXIT_USAGE: Result:= vheUsage;
    VIEW_HOST_EXIT_NO_WEBVIEW2: Result:= vheNoWebView2;
    VIEW_HOST_EXIT_WEBVIEW_FAILED: Result:= vheWebViewFailed;
    VIEW_HOST_EXIT_EMBED_TIMEOUT: Result:= vheEmbedTimeout;
  else
    Result:= vheOther;
  end;
end;

function ViewHostExitFallsBack(pKind: TViewHostExit): Boolean;
begin
  Result:= pKind <> vheClosed;
end;

function ViewHostShowedNoPage(pKind: TViewHostExit): Boolean;
begin
  Result:= pKind in [vheNoWebView2, vheWebViewFailed];
end;

function ViewHostEndedMessage(pExitCode: Cardinal): string;
begin
  Result:= if ClassifyViewHostExit(pExitCode) = vheClosed then 'The chart viewer was closed; the next chart starts it again.'
    else Format('The chart viewer stopped unexpectedly (code 0x%.8x). Ask the question again: the next chart starts it again.', [pExitCode]);
end;

function ViewHostExitMessage(pExitCode: Cardinal; const pReason: string): string;
begin
  case ClassifyViewHostExit(pExitCode) of
    vheClosed: Result:= 'The chart viewer was closed.';
    vheNotImplemented: Result:= 'This drag-lint-view.exe is the 1.60 skeleton and shows nothing yet; ' +
      'the chart opened in your browser instead.';
    vheUsage: Result:= 'drag-lint-view.exe refused its command line (exit 2: the bundle is missing or a flag is ' +
      'wrong); the chart opened in your browser instead.';
    vheNoWebView2: Result:= 'The chart panel needs the Microsoft Edge WebView2 Runtime, which is not installed ' +
      '(or WebView2Loader.dll is missing beside drag-lint-view.exe). Install the WebView2 Runtime from Microsoft; ' +
      'meanwhile the chart opened in your browser.';
    vheWebViewFailed: Result:= 'The chart viewer did not start: Microsoft Edge WebView2 is installed but refused to start, so the ' +
      'chart opened in your browser instead. Please ask the question again; if it fails again, close other programs that show ' +
      'drag-lint charts (another RAD Studio, the DL Console) and retry.';
    vheEmbedTimeout: Result:= 'drag-lint-view.exe started but did not dock into the panel, so it was stopped; ' +
      'the chart opened in your browser instead.';
  else
    Result:= Format('drag-lint-view.exe ended with exit code %d (0x%.8x); the chart opened in your browser instead.',
      [pExitCode, pExitCode]);
  end;
  if (pReason <> '') and ViewHostShowedNoPage(ClassifyViewHostExit(pExitCode)) then
    Result:= Result + ' The viewer says: ' + pReason;
end;

function OpenSourceMessage(const pFile: string; pLine: Integer): string;
begin
  if (pFile = '') or (pLine < 1) or (pFile.IndexOfAny([#9, #10, #13]) >= 0) then Exit('');
  Result:= pFile + #9 + IntToStr(pLine) + #10;
end;

function SendOpenSource(const pFile: string; pLine: Integer): Boolean;
var
  Msg: string;
  Bytes: TBytes;
  Pipe: THandle;
  Written: DWORD;
begin
  Result:= False;
  Msg:= OpenSourceMessage(pFile, pLine);
  if (Msg = '') or not WaitNamedPipe(OPEN_SOURCE_PIPE, PIPE_WAIT_MS) then Exit;
  Pipe:= CreateFile(OPEN_SOURCE_PIPE, GENERIC_WRITE, 0, nil, OPEN_EXISTING, 0, 0);
  if Pipe = INVALID_HANDLE_VALUE then Exit;
  try
    Bytes:= TEncoding.UTF8.GetBytes(Msg);
    Result:= WriteFile(Pipe, Bytes[0], Length(Bytes), Written, nil) and (Integer(Written) = Length(Bytes));
  finally
    CloseHandle(Pipe);
  end;
end;

{ TChartTabs }

constructor TChartTabs.Create;
begin
  inherited Create;
  FTabs:= TList<TChartTab>.Create;
end;

destructor TChartTabs.Destroy;
begin
  FTabs.Free;
  inherited Destroy;
end;

function TChartTabs.Count: Integer;
begin
  Result:= FTabs.Count;
end;

function TChartTabs.IndexOf(const pId: string): Integer;
begin
  for var I: Integer:= 0 to FTabs.Count - 1 do
    if FTabs[I].Id = pId then Exit(I);
  Result:= -1;
end;

function TChartTabs.Add(const pBundle, pTitle: string): string;
var
  T: TChartTab;
begin
  if FTabs.Count >= MAX_CHART_TABS then
    for var I: Integer:= 0 to FTabs.Count - 1 do
      if FTabs[I].Id <> FActiveId then
      begin
        FTabs.Delete(I);
        Break;
      end;
  Inc(FNextId);
  T.Id:= TAB_ID_PREFIX + IntToStr(FNextId);
  T.Bundle:= pBundle;
  T.Title:= pTitle;
  FTabs.Add(T);
  FActiveId:= T.Id;
  Result:= T.Id;
end;

procedure TChartTabs.ReplaceActive(const pBundle, pTitle: string);
begin
  var I: Integer:= IndexOf(FActiveId);
  if I < 0 then
  begin
    Add(pBundle, pTitle);
    Exit;
  end;
  var T: TChartTab:= FTabs[I];
  T.Bundle:= pBundle;
  T.Title:= pTitle;
  FTabs[I]:= T;
end;

function TChartTabs.Activate(const pId: string; out pBundle: string): Boolean;
begin
  var I: Integer:= IndexOf(pId);
  Result:= I >= 0;
  pBundle:= if Result then FTabs[I].Bundle else '';
  if Result then FActiveId:= pId;
end;

function TChartTabs.Close(const pId: string; out pNewActiveBundle: string): Boolean;
begin
  pNewActiveBundle:= '';
  var I: Integer:= IndexOf(pId);
  Result:= I >= 0;
  if not Result then Exit;
  FTabs.Delete(I);
  if pId <> FActiveId then Exit;
  if FTabs.Count = 0 then
  begin
    FActiveId:= '';
    Exit;
  end;
  if I > 0 then Dec(I);  { the left neighbour, else the tab that moved into the closed one's place }
  FActiveId:= FTabs[I].Id;
  pNewActiveBundle:= FTabs[I].Bundle;
end;

function TChartTabs.ActivateByUrl(const pUrl: string): Boolean;
begin
  var Path: string:= FileUrlToPath(pUrl);
  Result:= False;
  if Path = '' then Exit;
  for var T: TChartTab in FTabs do
    if SameText(BundleIndexHtml(T.Bundle), Path) then
    begin
      FActiveId:= T.Id;
      Exit(True);
    end;
end;

function TChartTabs.TabsJson: string;
begin
  var O: TJSONObject:= NewMessage('tabs');
  var A: TJSONArray:= TJSONArray.Create;
  O.AddPair('tabs', A);
  for var T: TChartTab in FTabs do
  begin
    var Item: TJSONObject:= TJSONObject.Create;
    Item.AddPair('id', T.Id);
    Item.AddPair('title', T.Title);
    A.AddElement(Item);
  end;
  O.AddPair('active', FActiveId);
  Result:= ToJsonAndFree(O);
end;

{ TChartHostPanel }

constructor TChartHostPanel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter:= bvNone;
  Caption:= '';
  FPending:= TStringList.Create;
  FEvents:= TList<TChartEvent>.Create;
  FEmbedTimeoutMs:= DEFAULT_EMBED_TIMEOUT_MS;
  FPollTimer:= TTimer.Create(Self);
  FPollTimer.Enabled:= False;
  FPollTimer.Interval:= POLL_MS;
  FPollTimer.OnTimer:= HandlePoll;
end;

destructor TChartHostPanel.Destroy;
begin
  KillHost;
  FEvents.Free;
  FPending.Free;
  inherited Destroy;
end;

function TChartHostPanel.HostProcessId: Cardinal;
begin
  Result:= if FHasProc then FProcInfo.dwProcessId else 0;
end;

function TChartHostPanel.Launch(const pExe, pBundle: string; pParentPid: Cardinal): Boolean;
var
  CmdLine: string;
  StartInfo: TStartupInfo;
begin
  KillHost;
  FLastLaunchError:= 0;
  FLastHostError:= '';
  CmdLine:= BuildViewHostCmdLine(pExe, NativeUInt(Handle), pParentPid, pBundle) + ThemeLaunchArgs;
  UniqueString(CmdLine);  { CreateProcessW may write into the buffer }
  FillChar(StartInfo, SizeOf(StartInfo), 0);
  StartInfo.cb:= SizeOf(StartInfo);
  { suspended, so the host is in the kill-on-close job BEFORE it starts the WebView2 browser processes }
  Result:= CreateProcess(PChar(pExe), PChar(CmdLine), nil, nil, False, CREATE_SUSPENDED, nil,
    PChar(ExtractFilePath(pExe)), StartInfo, FProcInfo);
  if not Result then
  begin
    FLastLaunchError:= GetLastError;
    Exit;
  end;
  FHasProc:= True;
  AssignToDragLintJob(FProcInfo.hProcess);
  ResumeThread(FProcInfo.hThread);
  FState:= chsStarting;
  FStartTick:= GetTickCount64;
  FPollTimer.Enabled:= True;
end;

function TChartHostPanel.Send(const pJson: string): Boolean;
begin
  Result:= False;
  if pJson = '' then Exit;
  case FState of
    chsStarting:
      begin
        FPending.Add(pJson);
        Result:= True;
      end;
    chsEmbedded: Result:= SendNow(pJson);
  end;
end;

function TChartHostPanel.SendNow(const pJson: string): Boolean;
var
  Bytes: TBytes;
  Cds: TCopyDataStruct;
  Res: DWORD_PTR;
begin
  Result:= False;
  if (FHostWindow = 0) or not IsWindow(FHostWindow) then Exit;
  Bytes:= TEncoding.UTF8.GetBytes(pJson);
  Cds.dwData:= VIEW_COPYDATA_ID;
  Cds.cbData:= Length(Bytes);
  Cds.lpData:= Pointer(Bytes);
  Res:= 0;
  { synchronous so the buffer stays valid while the host copies it; the timeout keeps a hung host from stalling
    the IDE }
  { HandleAllocated: during destruction the panel may have lost its parent, and Handle would then raise }
  Result:= (SendMessageTimeout(FHostWindow, WM_COPYDATA, WPARAM(if HandleAllocated then Handle else 0), LPARAM(@Cds), SMTO_ABORTIFHUNG or SMTO_NORMAL,
    SEND_TIMEOUT_MS, @Res) <> 0) and (Res <> 0);
end;

procedure TChartHostPanel.CloseProcHandles;
begin
  if not FHasProc then Exit;
  CloseHandle(FProcInfo.hThread);
  CloseHandle(FProcInfo.hProcess);
  FHasProc:= False;
  FProcInfo:= Default(TProcessInformation);
end;

procedure TChartHostPanel.KillHost;
begin
  FPollTimer.Enabled:= False;
  if FHasProc then
  begin
    { a clean close first, so the host ends its WebView2 browser processes itself }
    if (FState = chsEmbedded) and SendNow(EncodeHostCommand('close')) then
      WaitForSingleObject(FProcInfo.hProcess, CLOSE_WAIT_MS);
    if WaitForSingleObject(FProcInfo.hProcess, 0) <> WAIT_OBJECT_0 then
    begin
      TerminateProcess(FProcInfo.hProcess, 0);
      WaitForSingleObject(FProcInfo.hProcess, KILL_WAIT_MS);
    end;
    CloseProcHandles;
  end;
  FHostWindow:= 0;
  FState:= chsIdle;
  FPending.Clear;
  FRecreatePending:= False;
end;

function TChartHostPanel.IsHostWindow(pWnd: HWND): Boolean;
var
  Pid: DWORD;
begin
  Pid:= 0;
  if FHasProc and (pWnd <> 0) and IsWindow(pWnd) then GetWindowThreadProcessId(pWnd, Pid);
  Result:= FHasProc and (Pid <> 0) and (Pid = FProcInfo.dwProcessId);
end;

procedure TChartHostPanel.Docked(pHostWindow: HWND);
begin
  if FState <> chsStarting then Exit;
  FHostWindow:= pHostWindow;
  FState:= chsEmbedded;
  for var Json: string in FPending do SendNow(Json);
  FPending.Clear;
  if Assigned(FOnEmbedded) then FOnEmbedded(Self);
end;

procedure TChartHostPanel.HandlePoll(Sender: TObject);
var
  Code: DWORD;
begin
  if not FHasProc then
  begin
    FPollTimer.Enabled:= False;
    Exit;
  end;
  if GetExitCodeProcess(FProcInfo.hProcess, Code) and (Code <> STILL_ACTIVE) then
  begin
    CloseProcHandles;
    FPollTimer.Enabled:= False;
    FHostWindow:= 0;
    FState:= chsIdle;
    FPending.Clear;
    if Assigned(FOnHostExit) then FOnHostExit(Self, Code);
    Exit;
  end;
  if FState <> chsStarting then Exit;
  { fallback for a host that docks without saying "attached": a child window of its process }
  var Child: HWND:= FindWindowEx(Handle, 0, nil, nil);
  while (Child <> 0) and not IsHostWindow(Child) do Child:= FindWindowEx(Handle, Child, nil, nil);
  if Child <> 0 then Docked(Child)
  else if GetTickCount64 - FStartTick > FEmbedTimeoutMs then
  begin
    KillHost;
    if Assigned(FOnHostExit) then FOnHostExit(Self, VIEW_HOST_EXIT_EMBED_TIMEOUT);
  end;
end;

procedure TChartHostPanel.WMDestroy(var pMsg: TWMDestroy);
begin
  { TWinControl.Destroy of an owner form calls DestroyWindow on ITS handle, which skips DestroyWnd here; WM_DESTROY
    still arrives while the host's window (our child) exists, so the close command can reach it }
  WindowLost;
  inherited;  // dl:ok inherited-bare@246d -- a message handler passes WM_DESTROY on to the ancestor's handler of the same message
end;

procedure TChartHostPanel.DestroyWnd;
begin
  WindowLost;
  inherited DestroyWnd;
end;

procedure TChartHostPanel.WindowLost;
begin
  { the host is a child of this window and quits when it is gone, so it is closed now in every case (SF3: a
    recreate used to skip this and leave the host on a dead window); a panel that lives on gets a relaunch request }
  { DestroyWnd and then WM_DESTROY both arrive here: the second call keeps the first one's request }
  var Relaunch: Boolean:= (FHasProc or FRecreatePending) and (csDestroying not in ComponentState);
  KillHost;
  FRecreatePending:= Relaunch;
end;

procedure TChartHostPanel.CreateWnd;
begin
  inherited CreateWnd;
  if FRecreatePending then PostMessage(Handle, WM_CHART_RECREATED, 0, 0);
end;

procedure TChartHostPanel.WMChartRecreated(var pMsg: TMessage);  // dl:ok message-handler-without-inherited@5ad3 -- WM_CHART_RECREATED is this panel's own private message; there is no default processing to keep
begin
  if not FRecreatePending then Exit;  { a KillHost or a Launch since the post }
  FRecreatePending:= False;
  if Assigned(FOnWindowRecreated) then FOnWindowRecreated(Self);
end;

procedure TChartHostPanel.WMCopyData(var pMsg: TWMCopyData);
var
  E: TChartEvent;
begin
  pMsg.Result:= 0;
  if (pMsg.CopyDataStruct = nil) or (pMsg.CopyDataStruct.dwData <> VIEW_COPYDATA_ID) then Exit;
  { only the host's own windows may drive the IDE through this panel }
  if not IsHostWindow(HWND(pMsg.From)) then Exit;
  if (pMsg.CopyDataStruct.cbData = 0) or (pMsg.CopyDataStruct.cbData > MAX_EVENT_BYTES) then Exit;
  if not DecodeChartEvent(CopyDataText(pMsg.CopyDataStruct), E) then Exit;
  pMsg.Result:= 1;
  if E.Kind = cekAttached then
  begin
    Docked(if IsHostWindow(HWND(E.Hwnd)) then HWND(E.Hwnd) else HWND(pMsg.From));
    Exit;
  end;
  { posted to this window, so the host's SendMessage returns before the IDE opens a file or starts an ask, and an
    event for a panel destroyed meanwhile dies with its window }
  if E.Kind = cekHostError then FLastHostError:= E.Text;
  FEvents.Add(E);
  PostMessage(Handle, WM_CHART_EVENT, 0, 0);
end;

procedure TChartHostPanel.WMChartEvent(var pMsg: TMessage);  // dl:ok message-handler-without-inherited@1ceb -- WM_CHART_EVENT is this panel's own private message; there is no default processing to keep
begin
  while FEvents.Count > 0 do
  begin
    var E: TChartEvent:= FEvents[0];
    FEvents.Delete(0);
    if Assigned(FOnChartEvent) then FOnChartEvent(Self, E);
  end;
end;

end.
