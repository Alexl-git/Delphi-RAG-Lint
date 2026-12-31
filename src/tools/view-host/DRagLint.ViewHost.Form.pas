unit DRagLint.ViewHost.Form;

{ drag-lint 1.60 -- the viewer host window: one TEdgeBrowser, docked into the parent window given on the
  command line, filling its client rect and following its size, watching the parent process, and relaying
  the page bridge (DRagLint.ViewHost.Bridge) to the parent. Built in code (CreateNew): no .dfm.
  Host rules of spec 3.3 (docs\superpowers\specs\2026-11-28-g77-g78-shared-chart-viewer-design.md) apply:
  no ExecuteScript callback overload, every reaction to a WebView2 event deferred with TThread.ForceQueue,
  a cancelled navigation's NavigationCompleted ignored, UserDataFolder under %LOCALAPPDATA%\drag-lint\, one per running
  viewer (DRagLint.ViewHost.UserData). }

interface

uses
  Winapi.Windows, Winapi.Messages, System.Classes, Vcl.Forms, Vcl.ExtCtrls, Vcl.Edge, Winapi.WebView2,
  DRagLint.ViewHost.UserData,
  DRagLint.ViewHost.Args; // dl:unit DRagLint.ViewHost.Args accepted

type
  /// <summary>The drag-lint-view.exe window.</summary>
  /// <remarks>One per process; created and freed by RunViewHost on the main thread. Ends the message loop
  /// (Application.Terminate) when the parent process or window is gone, on a close command, when the
  /// WebView cannot be created, or when the user closes the top-level (debug) window.</remarks>
  TViewHostForm = class(TForm)
  strict private
    FArgs: TViewHostArgs;
    FParent: HWND;
    FParentProcess: THandle;
    FWeb: TEdgeBrowser;
    FUserData: TUserDataSlot;
    FLeftovers: TThread; { removes the folders of killed viewers; nil until the page starts }
    FWatch: TTimer;
    FWinEventHook: THandle;
    FHostExitCode: Integer;
    FReloaded: Boolean;
    procedure Quit(pCode: Integer);
    procedure FitToParent;
    procedure SendToParent(const pJson: string);
    procedure HandleCommand(const pJson: string);
    procedure WatchTick(Sender: TObject);
    procedure WebCreated(Sender: TCustomEdgeBrowser; AResult: HResult);
    procedure WebNavStart(Sender: TCustomEdgeBrowser; pArgs: TNavigationStartingEventArgs);
    procedure WebNavDone(Sender: TCustomEdgeBrowser; pIsSuccess: Boolean;
      pWebErrorStatus: COREWEBVIEW2_WEB_ERROR_STATUS);
    procedure WebMessage(Sender: TCustomEdgeBrowser; pArgs: TWebMessageReceivedEventArgs);
    procedure WebProcessFailed(Sender: TCustomEdgeBrowser; pKind: COREWEBVIEW2_PROCESS_FAILED_KIND);
    procedure FormClosed(Sender: TObject; var pAction: TCloseAction);
    procedure WMCopyData(var pMsg: TWMCopyData); message WM_COPYDATA;
  public
    /// <summary>Creates the window, docks it into pArgs.ParentHwnd (or shows it top-level when that is 0),
    /// starts the parent watch and starts creating the WebView, which then opens pArgs.BundleFile.</summary>
    /// <param name="pArgs">A command line ParseViewHostArgs accepted.</param>
    constructor CreateHost(const pArgs: TViewHostArgs);
    /// <summary>Stops the watch, unhooks and closes the parent process handle; ends the thread that removes old folders.</summary>
    /// <remarks>Waits LEFTOVER_END_MS at most for that thread. When it is in the middle of a large folder the program ends without the end of the
    /// RTL (DRagLint.Core.ThreadEnd); a later start removes the rest.</remarks>
    destructor Destroy; override;
    /// <summary>Called by the out-of-context WinEvent hook when the parent window moved or was resized.</summary>
    /// <param name="pHwnd">The window that changed.</param>
    procedure ParentLocationChanged(pHwnd: HWND);
    /// <summary>The process exit code once the message loop ended: VIEW_EXIT_OK, or VIEW_EXIT_WEBVIEW_FAILED when
    /// the WebView could not be created.</summary>
    property HostExitCode: Integer read FHostExitCode;
  end;

implementation

uses
  Winapi.ActiveX, Winapi.EdgeUtils, System.SysUtils, System.JSON, System.SyncObjs, Vcl.Controls, DRagLint.ViewHost.Bridge, DRagLint.ViewHost.Trace, DRagLint.UI.Theme,
  DRagLint.Core.ThreadEnd;

const
  LEFTOVER_PASSES = 3;
  LEFTOVER_PAUSE_MS = 5000;
  LEFTOVER_END_MS = 300;  { with the 1200 ms for the browser no more than the 1500 ms after which the parent ends the viewer by force }
  WATCH_INTERVAL_MS = 1000;
  TOP_LEVEL_LEFT = 60;
  TOP_LEVEL_TOP = 60;
  TOP_LEVEL_WIDTH = 1200;
  TOP_LEVEL_HEIGHT = 850;
  DRAGLINT_SCHEME = 'draglint:';
  { a browser runs the page of a window that is not visible (a tab behind another one, a desktop nobody looks at) at idle priority; on a
    busy machine such a page took up to a minute or never came }
  BROWSER_ARGS = '--disable-renderer-backgrounding';
  TOP_LEVEL_CAPTION = 'drag-lint view';

var
  GHost: TViewHostForm = nil;

{ every reaction to a WebView2 event or a sent message runs after it (spec 3.3 rule 1) }
procedure Later(const pProc: TThreadProcedure);
begin
  TThread.ForceQueue(nil, pProc);
end;

type
  { Removes the folders of killed viewers; a file task, so it does not hold up the page. More than one pass: helper processes of a browser that
    was just killed hold files for some seconds. }
  TLeftoverThread = class(TThread)
  strict private
    FStop: TEvent;
  protected
    procedure Execute; override;
    procedure TerminatedSet; override;
  public
    constructor Create;
    destructor Destroy; override;
  end;

constructor TLeftoverThread.Create;
begin
  FStop := TEvent.Create(nil, True, False, '');
  inherited Create(False);
end;

destructor TLeftoverThread.Destroy;
begin
  inherited Destroy; { waits for Execute }
  FStop.Free;
end;

procedure TLeftoverThread.TerminatedSet;
begin
  FStop.SetEvent;
end;

{ TUserDataSlot handles the file errors itself }
procedure TLeftoverThread.Execute; // dl:ok exception-escapes-thread@5ebd -- REVIEWED 2026-12-31 THREADS316: RemoveLeftovers handles its file errors; the rest is one wait
begin
  var Pass: Integer := 0;
  repeat
    TUserDataSlot.RemoveLeftovers(UserDataBase);
    Inc(Pass);
  until (Pass = LEFTOVER_PASSES) or (FStop.WaitFor(LEFTOVER_PAUSE_MS) <> wrTimeout);
end;

{ '' never comes here: RunViewHost has asked for the version before it made this window }
function WebView2Version: string;
var
  Version: PWideChar;
begin
  Result := '';
  Version := nil;
  if Succeeded(GetAvailableCoreWebView2BrowserVersionString(nil, Version)) and (Version <> nil) then
  begin
    Result := Version;
    CoTaskMemFree(Version);
  end;
end;

procedure ParentWinEvent(pHook: THandle; pEvent: DWORD; pHwnd: HWND; pObject, pChild: Longint;
  pThread, pTime: DWORD); stdcall;
begin
  if (GHost <> nil) and (pObject = OBJID_WINDOW) then
    GHost.ParentLocationChanged(pHwnd);
end;

constructor TViewHostForm.CreateHost(const pArgs: TViewHostArgs);
var
  ParentTid, ParentPid: DWORD;
begin
  CreateScaledNew(nil, 0);
  TDLTheme.ApplyToForm(Self); { EXETHEME25 }
  FArgs := pArgs;
  FParent := HWND(pArgs.ParentHwnd);
  FHostExitCode := VIEW_EXIT_OK;
  if pArgs.ParentPid <> 0 then
    FParentProcess := OpenProcess(SYNCHRONIZE, False, pArgs.ParentPid);
  FWeb := TEdgeBrowser.Create(Self);
  FWeb.Parent := Self;
  FWeb.Align := alClient;
  FUserData := TUserDataSlot.Create(UserDataBase);
  FWeb.UserDataFolder := FUserData.Folder;
  FWeb.AdditionalBrowserArguments := BROWSER_ARGS;
  FWeb.OnCreateWebViewCompleted := WebCreated;
  FWeb.OnNavigationStarting := WebNavStart;
  FWeb.OnNavigationCompleted := WebNavDone;
  FWeb.OnWebMessageReceived := WebMessage;
  FWeb.OnProcessFailed := WebProcessFailed;
  OnClose := FormClosed;
  if FParent <> 0 then
  begin
    BorderStyle := bsNone;
    ParentWindow := FParent;
    FitToParent;
    ParentTid := GetWindowThreadProcessId(FParent, @ParentPid);
    GHost := Self;
    FWinEventHook := SetWinEventHook(EVENT_OBJECT_LOCATIONCHANGE, EVENT_OBJECT_LOCATIONCHANGE, 0,
      @ParentWinEvent, ParentPid, ParentTid, WINEVENT_OUTOFCONTEXT);
  end
  else
  begin
    Caption := TOP_LEVEL_CAPTION;
    SetBounds(ScaleValue(TOP_LEVEL_LEFT), ScaleValue(TOP_LEVEL_TOP), ScaleValue(TOP_LEVEL_WIDTH), ScaleValue(TOP_LEVEL_HEIGHT));
  end;
  FWatch := TTimer.Create(Self);
  FWatch.Interval := WATCH_INTERVAL_MS;
  FWatch.OnTimer := WatchTick;
  FWatch.Enabled := True;
  Visible := True;
  SendToParent(HostEventJson('attached', ['hwnd', UIntToStr(NativeUInt(Handle)),
    'pid', UIntToStr(GetCurrentProcessId)]));
  Trace('create, folder ' + FUserData.Folder);
  FWeb.CreateWebView;
  Trace('create called');
end;

destructor TViewHostForm.Destroy;
begin
  GHost := nil;
  if FLeftovers <> nil then
    FLeftovers.Terminate; { waited for at the end: it has the time of the browser too }
  if FWinEventHook <> 0 then
    UnhookWinEvent(FWinEventHook);
  if FParentProcess <> 0 then
    CloseHandle(FParentProcess);
  inherited Destroy;
  FUserData.Free; { after the WebView, which the inherited part closes }
  if FLeftovers = nil then
    Exit;
  if WaitForThread(FLeftovers.Handle, LEFTOVER_END_MS) then
    FLeftovers.Free
  else
    ThreadLeftBehind; { its object stays: the thread uses it }
end;

procedure TViewHostForm.Quit(pCode: Integer);
begin
  if Application.Terminated then
    Exit;
  FHostExitCode := pCode;
  FWatch.Enabled := False;
  Application.Terminate;
end;

procedure TViewHostForm.FitToParent;
var
  R: TRect;
begin
  if (FParent = 0) or not IsWindow(FParent) or not Winapi.Windows.GetClientRect(FParent, R) then
    Exit;
  if (Left <> 0) or (Top <> 0) or (Width <> R.Right) or (Height <> R.Bottom) then
    SetBounds(0, 0, R.Right, R.Bottom);
end;

procedure TViewHostForm.ParentLocationChanged(pHwnd: HWND);
begin
  if pHwnd = FParent then
    FitToParent;
end;

procedure TViewHostForm.SendToParent(const pJson: string);
begin
  if FParent <> 0 then
    Trace('send ' + BoolToStr(SendBridgeJson(FParent, Handle, pJson), True) + ' ' + pJson);
end;

procedure TViewHostForm.WatchTick(Sender: TObject);
begin
  Trace('state ' + Ord(FWeb.BrowserControlState).ToString + ' last ' + IntToHex(FWeb.LastErrorCode) + ' browser ' + FWeb.BrowserProcessID.ToString);
  if (FParentProcess <> 0) and (WaitForSingleObject(FParentProcess, 0) = WAIT_OBJECT_0) then
    Quit(VIEW_EXIT_OK)
  else if (FParent <> 0) and not IsWindow(FParent) then
    Quit(VIEW_EXIT_OK)
  else
    FitToParent;
end;

procedure TViewHostForm.FormClosed(Sender: TObject; var pAction: TCloseAction);
begin
  pAction := caHide;
  Quit(VIEW_EXIT_OK);
end;

procedure TViewHostForm.WebCreated(Sender: TCustomEdgeBrowser; AResult: HResult);
begin
  Trace('created ' + IntToHex(AResult) + ' browser ' + FWeb.BrowserProcessID.ToString);
  if Failed(AResult) then
  begin
    SendToParent(HostEventJson('error', ['text', WebViewFailureText(WebView2Version, AResult)]));
    Later(procedure begin Quit(VIEW_EXIT_WEBVIEW_FAILED); end);
    Exit;
  end;
  { EXETHEME25: the page's prefers-color-scheme follows the host mode (--theme or the Windows app mode) }
  var Wv13: ICoreWebView2_13;
  var Profile: ICoreWebView2Profile;
  if Supports(FWeb.DefaultInterface, ICoreWebView2_13, Wv13) and Succeeded(Wv13.Get_Profile(Profile)) and Assigned(Profile) then
    Profile.Set_PreferredColorScheme(if TDLTheme.Mode = dtmDark then COREWEBVIEW2_PREFERRED_COLOR_SCHEME_DARK
      else COREWEBVIEW2_PREFERRED_COLOR_SCHEME_LIGHT);
  var Url := BundleFileUrl(FArgs.BundleFile);
  if not FileExists(GetEnvironmentVariable(ENV_VIEW_NO_PAGE)) then
    Later(procedure begin Trace('navigate ' + BoolToStr(FWeb.Navigate(Url), True)); end);
  if FLeftovers = nil then
    FLeftovers := TLeftoverThread.Create;
end;

{ spec 3.2 safety net: a draglint: navigation (an old bundle, or a page with no bridge) is cancelled and
  handed to the parent as a link message }
procedure TViewHostForm.WebNavStart(Sender: TCustomEdgeBrowser; pArgs: TNavigationStartingEventArgs);
var
  P: PWideChar;
begin
  P := nil;
  pArgs.ArgsInterface.Get_uri(P);
  var Uri: string := P;
  CoTaskMemFree(P);
  Trace('starting ' + Uri);
  if not Uri.StartsWith(DRAGLINT_SCHEME, True) then
    Exit;
  pArgs.ArgsInterface.Set_Cancel(1);
  Later(procedure begin SendToParent(LinkJson(Uri)); end);
end;

procedure TViewHostForm.WebNavDone(Sender: TCustomEdgeBrowser; pIsSuccess: Boolean;
  pWebErrorStatus: COREWEBVIEW2_WEB_ERROR_STATUS);
begin
  Trace('completed ' + BoolToStr(pIsSuccess, True) + ' ' + Ord(pWebErrorStatus).ToString);
  { spec 3.3 rule 2: a cancelled navigation completes unsuccessfully with status 14 -- not a failure }
  if not pIsSuccess and (pWebErrorStatus = COREWEBVIEW2_WEB_ERROR_STATUS_OPERATION_CANCELED) then
    Exit;
  var Url := FWeb.LocationURL;
  var Json := if pIsSuccess then HostEventJson('loaded', ['url', Url])
    else HostEventJson('navfail', ['url', Url, 'status', IntToStr(Ord(pWebErrorStatus))]);
  Later(procedure begin SendToParent(Json); end);
end;

procedure TViewHostForm.WebMessage(Sender: TCustomEdgeBrowser; pArgs: TWebMessageReceivedEventArgs);
var
  P: PWideChar;
begin
  P := nil;
  pArgs.ArgsInterface.Get_webMessageAsJson(P);
  var Json: string := P;
  CoTaskMemFree(P);
  Later(procedure begin SendToParent(Json); end);
end;

procedure TViewHostForm.WebProcessFailed(Sender: TCustomEdgeBrowser; pKind: COREWEBVIEW2_PROCESS_FAILED_KIND);
begin
  Trace('process failed, kind ' + Ord(pKind).ToString);
  if pKind = COREWEBVIEW2_PROCESS_FAILED_KIND_BROWSER_PROCESS_EXITED then
    Later(procedure
      begin
        SendToParent(HostEventJson('error', ['text', 'the WebView2 browser process ended']));
        Quit(VIEW_EXIT_WEBVIEW_FAILED);
      end)
  else if (pKind = COREWEBVIEW2_PROCESS_FAILED_KIND_RENDER_PROCESS_EXITED) and not FReloaded then
  begin
    FReloaded := True; { once: a page that ends its process every time must not go round for ever }
    Later(procedure begin FWeb.Refresh; end);
  end;
end;

procedure TViewHostForm.WMCopyData(var pMsg: TWMCopyData);
var
  Json: string;
begin
  { only a message naming the parent as sender drives the host (REV-160: any process could send it navigate / post /
    close). The sender handle is the wParam the sender wrote: a filter against stray senders, not authentication. }
  if not BridgeSenderAllowed(HWND(pMsg.From), FParent, FArgs.ParentPid) or
    not ReadBridgeJson(pMsg.CopyDataStruct, Json) then
  begin
    inherited;
    Exit;
  end;
  pMsg.Result := 1;
  { the sender is blocked until this returns: act after it, outside the sent-message dispatch }
  Later(procedure begin HandleCommand(Json); end);
end;

procedure TViewHostForm.HandleCommand(const pJson: string);
var
  Kind, Bundle, PageFile: string;
  Msg: TJSONValue;
begin
  var V := TJSONObject.ParseJSONValue(pJson);
  try
    if (V is not TJSONObject) or not TJSONObject(V).TryGetValue<string>('kind', Kind) then
    begin
      SendToParent(HostEventJson('error', ['text', 'not a bridge command: ' + pJson]));
      Exit;
    end;
    if Kind = 'navigate' then
    begin
      if TJSONObject(V).TryGetValue<string>('bundle', Bundle) and ResolveBundleFile(Bundle, PageFile) then
        FWeb.Navigate(BundleFileUrl(PageFile))
      else
        SendToParent(HostEventJson('error', ['text', 'navigate: bundle not found: ' + Bundle]));
    end
    else if Kind = 'back' then
      FWeb.GoBack
    else if Kind = 'forward' then
      FWeb.GoForward
    else if Kind = 'post' then
    begin
      Msg := TJSONObject(V).GetValue('message');
      if (Msg <> nil) and (FWeb.DefaultInterface = nil) then
        SendToParent(HostEventJson('error', ['text', 'post: WebView2 is not ready']))
      else if Msg <> nil then
        FWeb.DefaultInterface.PostWebMessageAsJson(PWideChar(Msg.ToJSON))
      else
        SendToParent(HostEventJson('error', ['text', 'post: no message']));
    end
    else if Kind = 'close' then
      Quit(VIEW_EXIT_OK)
    else
      SendToParent(HostEventJson('error', ['text', 'unknown command: ' + Kind]));
  finally
    V.Free;
  end;
end;

end.
