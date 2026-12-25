unit DragLint.Plugin.ChartView;

{ drag-lint 2.7 (CONSOLE27) -- the chart window without its IDE frame: the viewer host (TChartHostPanel), the tab list, the
  status line and the fall back to the browser. It was the inside of DragLint.Plugin.ChartFrame and moved here unchanged in
  behaviour, so that the dockable "drag-lint Chart" window of the IDE plugin and the Charts tab of dl-console.exe are the same
  code. No ToolsAPI: what differs between the two (where the viewer is, how a source line opens, how a question is asked again)
  comes in as events. }

interface

uses
  System.Classes
  , System.SysUtils
  , Vcl.Controls
  , Vcl.ExtCtrls
  , Vcl.StdCtrls
  , DragLint.Plugin.ChartHost  // dl:ok uses-global-census@1206 -- REVIEWED 2026-12-24 CONSOLE27: the unit uses ChartHost's TYPES and routines (TChartHostPanel, TChartTabs, the codec), not its globals; the census counts globals only
  ;

type
  /// <summary>Takes one text: a log line, or a page to open.</summary>
  /// <param name="pText">The text.</param>
  TChartTextProc = reference to procedure(const pText: string);
  /// <summary>Opens a source line.</summary>
  /// <param name="pFile">The file the page names.</param>
  /// <param name="pLine">1-based line.</param>
  TChartSourceProc = reference to procedure(const pFile: string; pLine: Integer);
  /// <summary>Asks a chart question again on another target.</summary>
  /// <param name="pQuestion">The question id.</param>
  /// <param name="pTarget">The new target.</param>
  TChartAskProc = reference to procedure(const pQuestion, pTarget: string);

  /// <summary>A panel that shows chart bundles in drag-lint-view.exe, one tab per chart.</summary>
  /// <remarks>Main thread only. One viewer process per panel, started with the first chart and ended with the panel. When the
  /// viewer cannot be used, every chart it was given opens through OnBrowse and the status line says why; nothing is raised.
  /// </remarks>
  TChartView = class(TCustomPanel)
  private
    FStatus: TLabel;
    FHost: TChartHostPanel;
    FLaunchTimer: TTimer;
    FTabs: TChartTabs;
    FLaunchedBundle: string;  { the bundle on the host's command line }
    FShownPage: string;  { the page the host loaded last; back / forward may land on a chart no tab holds any more }
    FUnshown: TStringList;  { the page of every bundle given since the last launch, until the host docks }
    FOnFindHost: TFunc<string>;
    FOnBrowse: TChartTextProc;
    FOnOpenSource: TChartSourceProc;
    FOnRecentre: TChartAskProc;
    FOnLog: TChartTextProc;
    FOnPageChange: TNotifyEvent;
    procedure HandleLaunchTimer(Sender: TObject);
    procedure HandleEmbedded(Sender: TObject);
    procedure HandleHostExit(Sender: TObject; pExitCode: Cardinal);
    procedure HandleWindowRecreated(Sender: TObject);
    procedure HandleChartEvent(Sender: TObject; const pEvent: TChartEvent);
    procedure Log(const pText: string);
    procedure SetStatus(const pText: string);
    function GetStatus: string;
    procedure SetShownPage(const pPage: string);
    procedure Browse(const pHtml: string);
    procedure FallBackToBrowser;
    procedure NavigateTo(const pBundle: string);
    procedure PostTabs;
    function ActiveBundle: string;
  public
    /// <summary>Creates the panel; no viewer runs yet.</summary>
    /// <param name="AOwner">The owner component.</param>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Ends the viewer, then frees the panel.</summary>
    destructor Destroy; override;
    /// <summary>Shows a bundle; starts the viewer when it does not run.</summary>
    /// <param name="pBundle">The bundle folder, or an .html file.</param>
    /// <param name="pTitle">The tab title.</param>
    /// <param name="pMode">ctmNew = a new tab; ctmCurrent = navigate the active tab, so back returns to the chart before.</param>
    procedure ShowBundle(const pBundle, pTitle: string; pMode: TChartTabMode);
    /// <summary>Goes one page back in the viewer's history.</summary>
    /// <returns>False when no viewer runs.</returns>
    function GoBack: Boolean;  // dl:ok unused-public-symbol -- REVIEWED 2026-12-24 CONSOLE27: called by DRagLint.Console.ChartsTab, which is not in the plugin's index
    /// <summary>Goes one page forward in the viewer's history.</summary>
    /// <returns>False when no viewer runs.</returns>
    function GoForward: Boolean;  // dl:ok unused-public-symbol -- REVIEWED 2026-12-24 CONSOLE27: called by DRagLint.Console.ChartsTab, which is not in the plugin's index
    /// <summary>The page on screen: the .html file the viewer loaded last, '' when none was loaded (also after a fall back to
    /// the browser).</summary>
    property ShownPage: string read FShownPage;
    /// <summary>The line above the chart; '' hides it.</summary>
    property Status: string read GetStatus write SetStatus;
    /// <summary>Answers the full path of drag-lint-view.exe; '' = not installed.</summary>
    property OnFindHost: TFunc<string> read FOnFindHost write FOnFindHost;
    /// <summary>Opens an .html file outside the panel (the fall back). Not set = the default browser.</summary>
    property OnBrowse: TChartTextProc read FOnBrowse write FOnBrowse;
    /// <summary>A click on a row of the page: file and 1-based line.</summary>
    property OnOpenSource: TChartSourceProc read FOnOpenSource write FOnOpenSource;
    /// <summary>A recentre in the page: question id and new target. The handler asks again and calls ShowBundle with
    /// ctmCurrent.</summary>
    /// <remarks>Both values come from another process: check them before use.</remarks>
    property OnRecentre: TChartAskProc read FOnRecentre write FOnRecentre;
    /// <summary>One line for a log.</summary>
    property OnLog: TChartTextProc read FOnLog write FOnLog;
    /// <summary>ShownPage changed.</summary>
    property OnPageChange: TNotifyEvent read FOnPageChange write FOnPageChange;
  end;

/// <summary>Opens a page with the program Windows has for .html files.</summary>
/// <param name="pHtml">The file; nothing happens when it does not exist.</param>
procedure OpenPageInBrowser(const pHtml: string);

implementation

uses
  Winapi.Windows
  , Winapi.ShellAPI
  ;

const
  LAUNCH_DELAY_MS = 50;
  CMD_BACK = 'back';
  CMD_FORWARD = 'forward';

procedure OpenPageInBrowser(const pHtml: string);
begin
  if (pHtml <> '') and FileExists(pHtml) then
    ShellExecute(0, 'open', PChar(pHtml), nil, nil, SW_SHOWNORMAL);  // dl:ok taint-command-injection -- REVIEWED 2026-12-24 CONSOLE27: an existing page the engine of the user wrote; no arguments are passed
end;

constructor TChartView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter:= bvNone;
  ShowCaption:= False;
  FUnshown:= TStringList.Create;
  FTabs:= TChartTabs.Create;

  FStatus:= TLabel.Create(Self);
  FStatus.Parent:= Self;
  FStatus.Align:= alTop;
  FStatus.Alignment:= taCenter;
  FStatus.WordWrap:= True;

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
end;

destructor TChartView.Destroy;
begin
  if FHost <> nil then FHost.KillHost;  { the panel does it too; explicit, so no host outlives the window }
  FTabs.Free;
  FUnshown.Free;
  inherited Destroy;
end;

procedure TChartView.Log(const pText: string);
begin
  if Assigned(FOnLog) then FOnLog(pText);
end;

procedure TChartView.SetStatus(const pText: string);
begin
  FStatus.Caption:= pText;
  FStatus.Visible:= pText <> '';
end;

function TChartView.GetStatus: string;
begin
  Result:= FStatus.Caption;
end;

procedure TChartView.SetShownPage(const pPage: string);
begin
  FShownPage:= pPage;
  if Assigned(FOnPageChange) then FOnPageChange(Self);
end;

procedure TChartView.Browse(const pHtml: string);
begin
  if Assigned(FOnBrowse) then FOnBrowse(pHtml) else OpenPageInBrowser(pHtml);
end;

function TChartView.ActiveBundle: string;
begin
  if not FTabs.Activate(FTabs.ActiveId, Result) then Result:= '';
end;

function TChartView.GoBack: Boolean;
begin
  Result:= FHost.Send(EncodeHostCommand(CMD_BACK));
end;

function TChartView.GoForward: Boolean;
begin
  Result:= FHost.Send(EncodeHostCommand(CMD_FORWARD));
end;

procedure TChartView.NavigateTo(const pBundle: string);
begin
  if FHost.Send(EncodeNavigate(pBundle)) then Exit;
  Log('the viewer did not take ' + pBundle + '; opened in the browser');
  Browse(BundleIndexHtml(pBundle));
  FUnshown.Clear;
end;

procedure TChartView.PostTabs;
begin
  FHost.Send(EncodePagePost(FTabs.TabsJson));
end;

procedure TChartView.ShowBundle(const pBundle, pTitle: string; pMode: TChartTabMode);
begin
  if pMode = ctmCurrent then FTabs.ReplaceActive(pBundle, pTitle) else FTabs.Add(pBundle, pTitle);
  { unshown until the viewer says loaded: a viewer that ends before that hands the chart to the browser }
  FUnshown.Add(BundleIndexHtml(pBundle));
  case FHost.State of
    chsIdle:
      begin
        if not FLaunchTimer.Enabled then
        begin
          SetStatus('Starting the chart viewer...');
          FLaunchTimer.Enabled:= True;
        end;
      end;
    chsStarting: ;  { HandleEmbedded navigates to the active tab once docked }
    chsEmbedded:
      NavigateTo(pBundle);
  end;
end;

procedure TChartView.HandleLaunchTimer(Sender: TObject);
var
  Exe: string;
begin
  FLaunchTimer.Enabled:= False;
  Exe:= if Assigned(FOnFindHost) then FOnFindHost() else '';
  if Exe = '' then
  begin
    SetStatus(VIEW_HOST_EXE + ' was not found beside this program or the engine; the chart opened in your browser.');
    FallBackToBrowser;
    Exit;
  end;
  FLaunchedBundle:= ActiveBundle;
  Log('launch ' + Exe + ' for ' + FLaunchedBundle);
  if not FHost.Launch(Exe, FLaunchedBundle, GetCurrentProcessId) then
  begin
    SetStatus(Format('%s could not be started (error %d); the chart opened in your browser.',
      [VIEW_HOST_EXE, FHost.LastLaunchError]));
    FallBackToBrowser;
  end;
end;

procedure TChartView.HandleEmbedded(Sender: TObject);
begin
  SetStatus('');
  Log('viewer docked');
  { a chart asked while the host was starting: show the active tab now (the strip follows on its "ready") }
  var B: string:= ActiveBundle;
  if (B <> '') and not SameText(B, FLaunchedBundle) then NavigateTo(B);
end;

procedure TChartView.FallBackToBrowser;
begin
  for var Html: string in FUnshown do Browse(Html);
  FUnshown.Clear;
  FTabs.Free;  { those charts live in the browser now }
  FTabs:= TChartTabs.Create;
  SetShownPage('');
end;

procedure TChartView.HandleHostExit(Sender: TObject; pExitCode: Cardinal);
var
  Kind: TViewHostExit;
begin
  Kind:= ClassifyViewHostExit(pExitCode);
  Log(Format('viewer ended, exit %d %s', [pExitCode, FHost.LastHostError]));
  { WebView2 fails after the viewer docked: it showed nothing, so its chart goes to the browser too }
  if (FUnshown.Count = 0) and ViewHostShowedNoPage(Kind) and (ActiveBundle <> '') then FUnshown.Add(BundleIndexHtml(ActiveBundle));
  if FUnshown.Count > 0 then
  begin
    { it never showed a page: everything it was given goes to the browser }
    SetStatus(ViewHostExitMessage(pExitCode, FHost.LastHostError));
    if ViewHostExitFallsBack(Kind) then FallBackToBrowser else FUnshown.Clear;
  end
  else
    SetStatus(ViewHostEndedMessage(pExitCode));
end;

procedure TChartView.HandleWindowRecreated(Sender: TObject);
begin
  { a dock / undock / style change gave the panel a new window and closed the viewer with the old one: start it
    again on the active tab; its page "ready" redraws the strip from FTabs }
  var B: string:= ActiveBundle;
  Log('panel window recreated; restarting the viewer on ' + B);
  if B = '' then Exit;
  FUnshown.Add(BundleIndexHtml(B));
  SetStatus('Restarting the chart viewer...');
  FLaunchTimer.Enabled:= True;
end;

procedure TChartView.HandleChartEvent(Sender: TObject; const pEvent: TChartEvent);
var
  B: string;
begin
  case pEvent.Kind of
    cekNone, cekAttached: ;  { nothing to show }
    cekOpen:
      if Assigned(FOnOpenSource) then FOnOpenSource(pEvent.FileName, pEvent.Line);
    cekRecentre:
      begin
        Log(Format('recentre %s on %s', [pEvent.Question, pEvent.Target]));
        if Assigned(FOnRecentre) then FOnRecentre(pEvent.Question, pEvent.Target);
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
      begin
        FUnshown.Clear;
        Log('loaded ' + pEvent.Text);
        if FTabs.ActivateByUrl(pEvent.Text) then PostTabs;  { back / forward may land on another tab's chart }
        SetShownPage(FileUrlToPath(pEvent.Text));
      end;
    cekNavFail:
      begin
        FUnshown.Clear;  { the viewer lives, but this page does not load: say so, a later end of the viewer must not open it }
        Log(Format('navigation failed (status %d): %s', [pEvent.Status, pEvent.Text]));
        SetStatus(Format('The chart page did not load (status %d); Browser opens it outside this window.', [pEvent.Status]));
      end;
    cekHostError:
      Log('viewer refused a command: ' + pEvent.Text);
  end;
end;

end.