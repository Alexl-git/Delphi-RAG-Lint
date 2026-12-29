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
  , DragLint.Plugin.ChartHost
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

  /// <summary>Answers a click in a page about code maps.</summary>
  /// <param name="pEvent">The click; its Kind is cekCodeMap.</param>
  TChartMapProc = reference to procedure(const pEvent: TChartEvent);
  /// <summary>Receives the places ticked in a font-replace page.</summary>
  /// <param name="pPlan">The plan the page shows.</param>
  /// <param name="pIds">The ids of the places, at least one.</param>
  TChartReplaceProc = reference to procedure(const pPlan: string; const pIds: TArray<string>);

  /// <summary>A panel that shows chart bundles in drag-lint-view.exe, one tab per chart.</summary>
  /// <remarks>Main thread only. One viewer process per panel, started with the first chart and ended with the panel. When the
  /// viewer cannot be used, every chart it was given opens through OnBrowse and the status line says why; nothing is raised.
  /// </remarks>
  TChartView = class(TCustomPanel)
  private
    FStatus: TLabel;
    FHost: TChartHostPanel;
    FLaunchTimer: TTimer;
    FWait: TTimer;  { runs from a launch or a navigation until the page is there }
    FOffer: TPanel;  { Try again / Open in browser, shown when the page does not come }
    FTabs: TChartTabs;
    FLaunchedBundle: string;  { the bundle on the host's command line }
    FShownPage: string;  { the page the host loaded last; back / forward may land on a chart no tab holds any more }
    FPageReady: Boolean;  { the page that is waited for has said ready and the viewer has not said loaded yet }
    FHeld: TArray<TChartEvent>;  { its clicks until then: ShownPage is still the page before it }
    FUnshown: TStringList;  { the page of every bundle given since the last launch, until the host docks }
    FOnFindHost: TFunc<string>;
    FOnBrowse: TChartTextProc;
    FOnOpenSource: TChartSourceProc;
    FOnRecentre: TChartAskProc;
    FOnCodeMap: TChartMapProc;
    FOnReplaceFonts: TChartReplaceProc;
    FOnChooseFont: TChartTextProc;
    FOnRealignForms: TNotifyEvent;
    FOnLog: TChartTextProc;
    FOnPageChange: TNotifyEvent;
    procedure AddOffer(const pName, pCaption: string; pLeft: Integer; pClick: TNotifyEvent);
    procedure ExpectPage;
    procedure StopWaiting;
    procedure Offer(const pText: string);
    procedure HandleWait(Sender: TObject);
    procedure TryAgain(Sender: TObject);
    procedure OpenOutside(Sender: TObject);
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
    function GoBack: Boolean;
    /// <summary>Goes one page forward in the viewer's history.</summary>
    /// <returns>False when no viewer runs.</returns>
    function GoForward: Boolean;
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
    /// <summary>A click in a page about code maps. Not set = the click does nothing.</summary>
    /// <remarks>The values come from another process: CodeMapCommand checks them against the command that drew the page.</remarks>
    property OnCodeMap: TChartMapProc read FOnCodeMap write FOnCodeMap;
    /// <summary>"Replace selected" in a font-replace page. Not set = the click does nothing.</summary>
    /// <remarks>The values come from another process: check them, and ask the user, before anything is written.</remarks>
    property OnReplaceFonts: TChartReplaceProc read FOnReplaceFonts write FOnReplaceFonts;
    /// <summary>"Replace this font..." in a font-report page: the font. Not set = the click does nothing.</summary>
    /// <remarks>The value comes from another process.</remarks>
    property OnChooseFont: TChartTextProc read FOnChooseFont write FOnChooseFont;
    /// <summary>"Write these changes..." in a form-realign page. Not set = the status line says where it works.</summary>
    /// <remarks>It comes from another process: ask the user before anything is written.</remarks>
    property OnRealignForms: TNotifyEvent read FOnRealignForms write FOnRealignForms;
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
  PAGE_WAIT_MS = 20000;  { more than the time the viewer has to dock; a chart needs 1 to 3 s, also on a busy machine }
  { the events whose handler asks for ShownPage or belongs to the page they come from }
  CLICKS_IN_A_PAGE = [cekOpen, cekRecentre, cekCodeMap, cekReplaceFonts, cekChooseFont, cekRealignForms];
  OFFER_GAP = 6;
  OFFER_BUTTON_W = 130;
  OFFER_BUTTON_H = 26;
  CMD_BACK = 'back';
  CMD_FORWARD = 'forward';
  NO_REALIGN = 'This page writes in RAD Studio only. Here, run the command drag-lint form-realign again with --apply.';

procedure OpenPageInBrowser(const pHtml: string);
begin
  if (pHtml <> '') and FileExists(pHtml) then
    ShellExecute(0, 'open', PChar(pHtml), nil, nil, SW_SHOWNORMAL);  // dl:ok taint-command-injection@fafa -- REVIEWED 2026-12-25 CONSOLE27: an existing page the engine of the user wrote; no arguments are passed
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

  FOffer:= TPanel.Create(Self);
  FOffer.Parent:= Self;
  FOffer.Visible:= False;
  FOffer.BevelOuter:= bvNone;
  FOffer.ShowCaption:= False;
  FOffer.Height:= ScaleValue(OFFER_BUTTON_H + OFFER_GAP * 2);
  FOffer.Align:= alTop;
  AddOffer('btnChartRetry', 'Try &again', OFFER_GAP, TryAgain);
  AddOffer('btnChartOutside', 'Open in b&rowser', OFFER_GAP * 2 + OFFER_BUTTON_W, OpenOutside);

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

  FWait:= TTimer.Create(Self);
  FWait.Enabled:= False;
  FWait.Interval:= PAGE_WAIT_MS;
  FWait.OnTimer:= HandleWait;
end;

procedure TChartView.AddOffer(const pName, pCaption: string; pLeft: Integer; pClick: TNotifyEvent);
var
  Button: TButton;
begin
  Button:= TButton.Create(Self);
  Button.Name:= pName;
  Button.Caption:= pCaption;
  Button.Parent:= FOffer;
  Button.SetBounds(ScaleValue(pLeft), ScaleValue(OFFER_GAP), ScaleValue(OFFER_BUTTON_W), ScaleValue(OFFER_BUTTON_H));
  Button.OnClick:= pClick;
end;

procedure TChartView.ExpectPage;
begin
  StopWaiting;
  FWait.Enabled:= True;
end;

procedure TChartView.StopWaiting;
begin
  FPageReady:= False;
  FHeld:= nil;
  FWait.Enabled:= False;
  if not FOffer.Visible then Exit;
  FOffer.Visible:= False;
  SetStatus('');
end;

procedure TChartView.Offer(const pText: string);
begin
  FWait.Enabled:= False;
  SetStatus(pText);
  FOffer.Visible:= True;
  FOffer.Top:= FStatus.Top + FStatus.Height;  { below the text }
end;

procedure TChartView.HandleWait(Sender: TObject);
begin
  Log(Format('no page after %d s', [PAGE_WAIT_MS div MSecsPerSec]));
  Offer('The chart viewer runs, but the chart has not appeared yet. It may still come; or:');
end;

procedure TChartView.TryAgain(Sender: TObject);
begin
  StopWaiting;
  Log('try again');
  FHost.KillHost;
  SetStatus('Starting the chart viewer...');
  FLaunchTimer.Enabled:= True;
end;

procedure TChartView.OpenOutside(Sender: TObject);
begin
  Browse(BundleIndexHtml(ActiveBundle));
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
  if FHost.Send(EncodeNavigate(pBundle)) then
  begin
    ExpectPage;
    Exit;
  end;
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
  if FHost.Launch(Exe, FLaunchedBundle, GetCurrentProcessId) then
    ExpectPage
  else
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
  StopWaiting;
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
  if FPageReady and (pEvent.Kind in CLICKS_IN_A_PAGE) then
  begin
    FHeld:= FHeld + [pEvent];
    Exit;
  end;
  case pEvent.Kind of
    cekNone, cekAttached: ;  { nothing to show }
    cekOpen:
      if Assigned(FOnOpenSource) then FOnOpenSource(pEvent.FileName, pEvent.Line);
    cekRecentre:
      begin
        Log(Format('recentre %s on %s', [pEvent.Question, pEvent.Target]));
        if Assigned(FOnRecentre) then FOnRecentre(pEvent.Question, pEvent.Target);
      end;
    cekCodeMap:
      if Assigned(FOnCodeMap) then FOnCodeMap(pEvent);
    cekReplaceFonts:
      if Assigned(FOnReplaceFonts) then FOnReplaceFonts(pEvent.Plan, pEvent.Ids);
    cekChooseFont:
      if Assigned(FOnChooseFont) then FOnChooseFont(pEvent.Font);
    cekRealignForms:
      if Assigned(FOnRealignForms) then FOnRealignForms(Self) else SetStatus(NO_REALIGN);
    cekTab:
      if FTabs.Activate(pEvent.Id, B) then NavigateTo(B);
    cekCloseTab:
      if FTabs.Close(pEvent.Id, B) then
      begin
        if B <> '' then NavigateTo(B) else PostTabs;
      end;
    cekReady:
      begin
        FPageReady:= FWait.Enabled or FOffer.Visible;  { back / forward is not waited for }
        PostTabs;  { the page's listener is up: draw the strip }
      end;
    cekLoaded:
      begin
        var Held: TArray<TChartEvent>:= FHeld;
        StopWaiting;
        FUnshown.Clear;
        Log('loaded ' + pEvent.Text);
        if FTabs.ActivateByUrl(pEvent.Text) then PostTabs;  { back / forward may land on another tab's chart }
        SetShownPage(FileUrlToPath(pEvent.Text));
        for var Click: TChartEvent in Held do HandleChartEvent(Sender, Click);
      end;
    cekNavFail:
      begin
        StopWaiting;
        FUnshown.Clear;  { the viewer lives, but this page does not load: say so, a later end of the viewer must not open it }
        Log(Format('navigation failed (status %d): %s', [pEvent.Status, pEvent.Text]));
        Offer(Format('The chart page did not load (status %d).', [pEvent.Status]));
      end;
    cekHostError:
      Log('viewer refused a command: ' + pEvent.Text);
  end;
end;

end.
