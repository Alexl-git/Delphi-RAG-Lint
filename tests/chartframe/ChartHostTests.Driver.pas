unit ChartHostTests.Driver;

{ TChartHostPanel against StubViewHost.exe (built beside the test exe by the DLTester twin DLT.T5cs4.V160Chartframe (tests\dltester\areas\t5cs4)):
  launch -> embed, resize reaches the child, bundles sent before the embed are delivered in order, the host's open /
  recentre events arrive decoded, a "no WebView2" host reports exit 3, and freeing the panel leaves no host process.
  A recreated or re-parented panel window (dock, undock, style change) closes the host with the old window and
  raises OnWindowRecreated once the new window exists; relaunched from there, the new host docks into it. }

interface

uses
  DUnitX.TestFramework
  , System.SysUtils
  , System.Generics.Collections
  , Vcl.Forms
  , DragLint.Plugin.ChartHost
  ;

type
  [TestFixture]
  TChartHostDriverTests = class
  private
    FForm: TForm;
    FPanel: TChartHostPanel;
    FEvents: TList<TChartEvent>;
    FExitCode: Int64;
    FEmbedded: Integer;
    FRecreated: Integer;
    FRelaunchBundle: string;
    FForm2: TForm;
    FWork: string;
    FLog: string;
    procedure HandleEvent(Sender: TObject; const pEvent: TChartEvent);
    procedure HandleExit(Sender: TObject; pExitCode: Cardinal);
    procedure HandleEmbedded(Sender: TObject);
    procedure HandleRecreated(Sender: TObject);
    procedure CheckHostRelaunchedAfter(const pChange: TProc);
    function StubExe: string;
    function MakeBundle(const pName: string): string;
    function WaitFor(const pCond: TFunc<Boolean>; pMs: Cardinal): Boolean;
    function LogText: string;
    procedure LaunchAndEmbed(const pBundle: string);
    function RealHost: string;
    function LoadedCount(const pDirName: string): Integer;
  public
    [Setup] procedure SetUp;
    [TearDown] procedure TearDown;
    [Test] procedure LaunchEmbedsAsChild;
    [Test] procedure BundlesBeforeEmbedArriveInOrder;
    [Test] procedure HostEventsArriveDecoded;
    [Test] procedure NoWebView2HostReportsExit3;
    /// <summary>A viewer that docks and then cannot start WebView2: exit 4, and its reason stays readable until the next launch.</summary>
    [Test] procedure FailedWebViewKeepsItsReason;
    /// <summary>The chart view (IDE window and DL Console): a viewer that docks and then cannot start WebView2 hands its chart to the browser, and the status line ends with the viewer's own reason.</summary>
    [Test] procedure ViewFallsBackWithTheReason;
    [Test] procedure FreeingThePanelClosesTheHost;
    [Test] procedure ShowBundleWithoutHostIsRefused;
    [Test] procedure RecreatedWindowRelaunchesTheHost;
    [Test] procedure ReparentedWindowRelaunchesTheHost;
    [Test] procedure RecreateAfterKillHostRelaunchesNothing;
    [Test] procedure RealHostDocksLoadsFollowsSizeAndNavigates;
    [Test] procedure RealHostWithoutRuntimeExits3;
    /// <summary>The real viewer beside one that WebView2 will not share a folder with: exit 4, and the panel's text ends with the viewer's own reason.</summary>
    [Test] procedure RealHostRefusedStartShowsItsReason;
  end;

implementation

uses
  Winapi.Windows
  , System.IOUtils
  , System.Classes
  , DragLint.Plugin.ChartView
  ;

const
  WAIT_MS = 10000;
  NO_EXIT = -1;
  PANEL_W = 420;
  PANEL_H = 260;
  STEP_MS = 10;
  FORM_MARGIN = 60;
  SHRINK_W = 100;
  SHRINK_H = 50;
  EVENTS_FOR_TWO = 4;  { open + recentre per navigate }
  LOG_TRIES = 50;
  QUIET_MS = 1000;  { how long a test waits for an event that must NOT come }

procedure TChartHostDriverTests.SetUp;
begin
  FWork:= TPath.Combine(TPath.GetTempPath, 'dl-chartframe-' + IntToStr(GetCurrentProcessId) + '-' +
    IntToStr(GetTickCount64));
  TDirectory.CreateDirectory(FWork);
  FLog:= TPath.Combine(FWork, 'stub.log');
  SetEnvironmentVariable('DRAGLINT_STUB_VIEW_LOG', PChar(FLog));
  FEvents:= TList<TChartEvent>.Create;
  FExitCode:= NO_EXIT;
  FEmbedded:= 0;
  FForm:= TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, PANEL_W + FORM_MARGIN, PANEL_H + FORM_MARGIN);
  FPanel:= TChartHostPanel.Create(FForm);
  FPanel.Parent:= FForm;
  FPanel.SetBounds(0, 0, PANEL_W, PANEL_H);
  FPanel.OnChartEvent:= HandleEvent;
  FPanel.OnHostExit:= HandleExit;
  FPanel.OnEmbedded:= HandleEmbedded;
  FPanel.OnWindowRecreated:= HandleRecreated;
  FRecreated:= 0;
  FRelaunchBundle:= '';
  FForm.Show;
end;

procedure TChartHostDriverTests.TearDown;
begin
  FForm.Free;
  FreeAndNil(FForm2);
  FEvents.Free;
  try
    TDirectory.Delete(FWork, True);
  except
    { a log still open by a dying stub: the folder is in TEMP, left for the OS }
  end;
end;

procedure TChartHostDriverTests.HandleEvent(Sender: TObject; const pEvent: TChartEvent);
begin
  FEvents.Add(pEvent);
end;

procedure TChartHostDriverTests.HandleExit(Sender: TObject; pExitCode: Cardinal);
begin
  FExitCode:= pExitCode;
end;

procedure TChartHostDriverTests.HandleEmbedded(Sender: TObject);
begin
  Inc(FEmbedded);
end;

procedure TChartHostDriverTests.HandleRecreated(Sender: TObject);
begin
  Inc(FRecreated);
  if FRelaunchBundle <> '' then FPanel.Launch(StubExe, FRelaunchBundle, GetCurrentProcessId);
end;

function TChartHostDriverTests.StubExe: string;
begin
  Result:= TPath.Combine(ExtractFilePath(ParamStr(0)), 'StubViewHost.exe');
end;

function TChartHostDriverTests.MakeBundle(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
  TDirectory.CreateDirectory(Result);
  TFile.WriteAllText(TPath.Combine(Result, BUNDLE_INDEX_HTML), '<html></html>');
end;

function TChartHostDriverTests.WaitFor(const pCond: TFunc<Boolean>; pMs: Cardinal): Boolean;
var
  Stop: UInt64;
begin
  Stop:= GetTickCount64 + pMs;
  repeat
    Application.ProcessMessages;  // dl:ok processmessages-in-loop@6635 -- the test pump: a console test has no other message loop, and the waits are bounded
    if pCond() then Exit(True);
    Sleep(STEP_MS);  // dl:ok sleep-in-vcl@b696 -- the bounded test pump between two ProcessMessages calls
  until GetTickCount64 > Stop;
  Result:= pCond();
end;

function TChartHostDriverTests.LogText: string;
begin
  Result:= '';
  for var Try_: Integer:= 1 to LOG_TRIES do  { the stub may be appending right now }
    try
      if TFile.Exists(FLog) then Result:= TFile.ReadAllText(FLog, TEncoding.UTF8);
      Exit;
    except  // dl:ok try-except-swallowed@34a6 -- not swallowed: only the two sharing-violation classes are caught, each retries; any other exception propagates
      on EInOutError do Sleep(STEP_MS);  // dl:ok sleep-in-vcl@d4f0 -- retry while the stub appends; at most LOG_TRIES x 10 ms
      on EFileStreamError do Sleep(STEP_MS);  // dl:ok sleep-in-vcl@f9e1 -- retry while the stub appends; at most LOG_TRIES x 10 ms
    end;
end;

procedure TChartHostDriverTests.LaunchAndEmbed(const pBundle: string);
begin
  Assert.IsTrue(FileExists(StubExe), 'stub host built beside the test exe: ' + StubExe);
  Assert.IsTrue(FPanel.Launch(StubExe, pBundle, GetCurrentProcessId), 'launch, error ' +
    IntToStr(FPanel.LastLaunchError));
  Assert.IsTrue(WaitFor(function: Boolean begin Result:= FPanel.State = chsEmbedded end, WAIT_MS),
    'embedded within 10 s; log: ' + LogText);
end;

procedure TChartHostDriverTests.LaunchEmbedsAsChild;
begin
  LaunchAndEmbed(MakeBundle('b1'));
  Assert.AreEqual(1, FEmbedded, 'OnEmbedded once');
  Assert.IsTrue(FPanel.HostWindow <> 0, 'host window known');
  Assert.IsTrue(GetParent(FPanel.HostWindow) = FPanel.Handle, 'the host window is a child of the panel');
  Assert.Contains(LogText, 'parent=' + IntToStr(NativeUInt(FPanel.Handle)) + ' pid=' + IntToStr(GetCurrentProcessId),
    'the host was given this panel and this process');
end;

procedure TChartHostDriverTests.BundlesBeforeEmbedArriveInOrder;
var
  B2, B3, L: string;
begin
  Assert.IsTrue(FPanel.Launch(StubExe, MakeBundle('b1'), GetCurrentProcessId), 'launch');
  B2:= MakeBundle('b2');
  B3:= MakeBundle('b3');
  Assert.IsTrue(FPanel.Send(EncodeNavigate(B2)), 'queued while starting');
  Assert.IsTrue(FPanel.Send(EncodeNavigate(B3)), 'queued while starting');
  Assert.IsTrue(WaitFor(function: Boolean begin Result:= FEvents.Count >= EVENTS_FOR_TWO end, WAIT_MS),
    'both bundles answered; log: ' + LogText);
  L:= LogText;
  Assert.IsTrue(L.Contains('navigate '), 'navigates delivered');
  Assert.IsTrue(Pos(ExtractFileName(B2) + '"', L) < Pos(ExtractFileName(B3) + '"', L), 'in order');
end;

procedure TChartHostDriverTests.HostEventsArriveDecoded;
var
  B2: string;
begin
  LaunchAndEmbed(MakeBundle('b1'));
  B2:= MakeBundle('b2');
  Assert.IsTrue(FPanel.Send(EncodeNavigate(B2)));
  Assert.IsTrue(WaitFor(function: Boolean begin Result:= FEvents.Count >= 2 end, WAIT_MS),
    'open + recentre arrived; log: ' + LogText);
  Assert.AreEqual(Ord(cekOpen), Ord(FEvents[0].Kind));
  Assert.AreEqual(B2, FEvents[0].FileName, 'the open names the bundle the stub got');
  Assert.AreEqual(1, FEvents[0].Line);
  Assert.AreEqual(Ord(cekRecentre), Ord(FEvents[1].Kind));
  Assert.AreEqual('Stub.Target1', FEvents[1].Target);
end;

procedure TChartHostDriverTests.NoWebView2HostReportsExit3;
begin
  Assert.IsTrue(FPanel.Launch(StubExe, MakeBundle('exit3-bundle'), GetCurrentProcessId), 'launch');
  Assert.IsTrue(WaitFor(function: Boolean begin Result:= FExitCode <> NO_EXIT end, WAIT_MS), 'exit seen');
  Assert.AreEqual(Int64(VIEW_HOST_EXIT_NO_WEBVIEW2), FExitCode);
  Assert.AreEqual(Ord(chsIdle), Ord(FPanel.State), 'idle again');
  Assert.AreEqual(Cardinal(0), FPanel.HostProcessId);
end;

procedure TChartHostDriverTests.FailedWebViewKeepsItsReason;
begin
  LaunchAndEmbed(MakeBundle('exit4-bundle'));
  Assert.IsTrue(WaitFor(function: Boolean begin Result:= FExitCode <> NO_EXIT end, WAIT_MS), 'exit seen');
  Assert.AreEqual(Int64(VIEW_HOST_EXIT_WEBVIEW_FAILED), FExitCode);
  Assert.AreEqual('stub: WebView2 did not start', FPanel.LastHostError);
  LaunchAndEmbed(MakeBundle('b1'));
  Assert.AreEqual('', FPanel.LastHostError, 'the next launch clears it');
end;

procedure TChartHostDriverTests.ViewFallsBackWithTheReason;
var
  View: TChartView;
  Browsed: string;
  Bundle: string;
begin
  Browsed:= '';
  Bundle:= MakeBundle('exit4-bundle');
  View:= TChartView.Create(FForm);
  View.Parent:= FForm;
  View.SetBounds(0, 0, PANEL_W, PANEL_H);
  View.OnFindHost:= function: string begin Result:= StubExe end;
  View.OnBrowse:= procedure(const pText: string) begin Browsed:= Browsed + pText end;
  View.ShowBundle(Bundle, 'chart', ctmNew);
  Assert.IsTrue(WaitFor(function: Boolean begin Result:= Browsed <> '' end, WAIT_MS), 'the chart went to the browser; log: ' + LogText);
  Assert.AreEqual(TPath.Combine(Bundle, BUNDLE_INDEX_HTML), Browsed, 'once, and this chart');
  Assert.EndsWith('stub: WebView2 did not start', View.Status, 'the status line gives the reason');
end;

procedure TChartHostDriverTests.FreeingThePanelClosesTheHost;
var
  Pid: Cardinal;
  H: THandle;
begin
  LaunchAndEmbed(MakeBundle('b1'));
  Pid:= FPanel.HostProcessId;
  Assert.IsTrue(Pid <> 0, 'host pid known');
  H:= OpenProcess(SYNCHRONIZE, False, Pid);
  Assert.IsTrue(H <> 0, 'host process open');
  try
    FreeAndNil(FForm);  { frees the panel }
    Assert.AreEqual(Cardinal(WAIT_OBJECT_0), WaitForSingleObject(H, WAIT_MS), 'host gone after the panel is freed');
  finally
    CloseHandle(H);
  end;
  Assert.AreEqual(0, FRecreated, 'freeing the panel asks for no relaunch');
  Assert.AreEqual(Int64(NO_EXIT), FExitCode, 'a deliberate end raises no OnHostExit');
  Assert.Contains(LogText, 'close ', 'ended by the close command, not killed');
end;

procedure TChartHostDriverTests.ShowBundleWithoutHostIsRefused;
begin
  Assert.IsFalse(FPanel.Send(EncodeNavigate(MakeBundle('b1'))), 'no host running');
end;

{ ---- SF3: the panel window is recreated or re-parented while a host runs ---- }

type
  TPanelAccess = class(TChartHostPanel);  { RecreateWnd is protected }

procedure TChartHostDriverTests.CheckHostRelaunchedAfter(const pChange: TProc);
var
  OldPid, NewPid: Cardinal;
  H: THandle;
begin
  LaunchAndEmbed(MakeBundle('b1'));
  OldPid:= FPanel.HostProcessId;
  var OldWnd: HWND:= FPanel.Handle;
  H:= OpenProcess(SYNCHRONIZE, False, OldPid);
  Assert.IsTrue(H <> 0, 'old host process open');
  FRelaunchBundle:= MakeBundle('b2');
  try
    pChange();
    Assert.AreEqual(Cardinal(WAIT_OBJECT_0), WaitForSingleObject(H, WAIT_MS), 'the old host ended with the old window');
  finally
    CloseHandle(H);
  end;
  Assert.IsTrue(FPanel.Handle <> OldWnd, 'the panel has a new window');
  Assert.IsTrue(WaitFor(function: Boolean begin Result:= FPanel.State = chsEmbedded end, WAIT_MS),
    'a new host docked; log: ' + LogText);
  Assert.AreEqual(1, FRecreated, 'OnWindowRecreated once');
  NewPid:= FPanel.HostProcessId;
  Assert.IsTrue((NewPid <> 0) and (NewPid <> OldPid), 'a new host process');
  Assert.IsTrue(GetParent(FPanel.HostWindow) = FPanel.Handle, 'the new host is a child of the NEW window');
  Assert.Contains(LogText, 'start bundle=' + FRelaunchBundle + ' parent=' + IntToStr(NativeUInt(FPanel.Handle)),
    'relaunched on the bundle the handler named, docked into the new window');
  Assert.Contains(LogText, 'close ', 'the old host was closed by the close command');
  Assert.AreEqual(Int64(NO_EXIT), FExitCode, 'a relaunch raises no OnHostExit');
end;

procedure TChartHostDriverTests.RecreatedWindowRelaunchesTheHost;
begin
  CheckHostRelaunchedAfter(procedure begin TPanelAccess(FPanel).RecreateWnd; end);
end;

procedure TChartHostDriverTests.ReparentedWindowRelaunchesTheHost;
begin
  FForm2:= TForm.CreateNew(nil);
  FForm2.SetBounds(PANEL_W, 0, PANEL_W + FORM_MARGIN, PANEL_H + FORM_MARGIN);
  FForm2.Show;
  CheckHostRelaunchedAfter(procedure begin FPanel.Parent:= FForm2; end);  { a dock / undock moves the panel }
end;

procedure TChartHostDriverTests.RecreateAfterKillHostRelaunchesNothing;
begin
  LaunchAndEmbed(MakeBundle('b1'));
  FPanel.KillHost;
  FRelaunchBundle:= MakeBundle('b2');
  TPanelAccess(FPanel).RecreateWnd;
  WaitFor(function: Boolean begin Result:= FRecreated > 0 end, QUIET_MS);
  Assert.AreEqual(0, FRecreated, 'no host ran: nothing to relaunch');
  Assert.AreEqual(Ord(chsIdle), Ord(FPanel.State));
end;

{ ---- against the real drag-lint-view.exe (VIEWHOST), when DRAGLINT_CHART_REAL_HOST names it ---- }

function TChartHostDriverTests.RealHost: string;
begin
  Result:= GetEnvironmentVariable('DRAGLINT_CHART_REAL_HOST');
  if (Result <> '') and not FileExists(Result) then Result:= '';
end;

function TChartHostDriverTests.LoadedCount(const pDirName: string): Integer;
begin
  Result:= 0;
  for var E: TChartEvent in FEvents do
    if (E.Kind = cekLoaded) and E.Text.Contains('/' + pDirName + '/') then Inc(Result);
end;

procedure TChartHostDriverTests.RealHostDocksLoadsFollowsSizeAndNavigates;
var
  Exe, B2: string;
  R: TRect;
  Pid: Cardinal;
  H: THandle;
begin
  Exe:= RealHost;
  if Exe = '' then
  begin
    Assert.Pass('skipped: DRAGLINT_CHART_REAL_HOST is not set (the DLTester twin DLT.T5cs4.V160Chartframe -HostExe)');
    Exit;
  end;
  Assert.IsTrue(FPanel.Launch(Exe, MakeBundle('r1'), GetCurrentProcessId), 'launch');
  Assert.IsTrue(WaitFor(function: Boolean begin Result:= FPanel.State = chsEmbedded end, WAIT_MS * 2), 'docked');
  Assert.IsTrue(GetAncestor(FPanel.HostWindow, GA_PARENT) = FPanel.Handle, 'the host window is a child of the panel');
  Assert.IsTrue(WaitFor(function: Boolean begin Result:= LoadedCount('r1') > 0 end, WAIT_MS * 2), 'first bundle loaded');
  FPanel.SetBounds(0, 0, PANEL_W - SHRINK_W, PANEL_H - SHRINK_H);
  Assert.IsTrue(WaitFor(function: Boolean
    begin
      GetClientRect(FPanel.HostWindow, R);
      Result:= (R.Width = FPanel.ClientWidth) and (R.Height = FPanel.ClientHeight);
    end, WAIT_MS), 'the host follows the panel size');
  B2:= MakeBundle('r2');
  Assert.IsTrue(FPanel.Send(EncodeNavigate(B2)), 'navigate taken');
  Assert.IsTrue(WaitFor(function: Boolean begin Result:= LoadedCount('r2') > 0 end, WAIT_MS * 2), 'second bundle loaded');
  Assert.IsTrue(FPanel.Send(EncodeHostCommand('back')), 'back taken');
  Assert.IsTrue(WaitFor(function: Boolean begin Result:= LoadedCount('r1') > 1 end, WAIT_MS * 2), 'back reloaded r1');
  Assert.IsTrue(FPanel.Send(EncodeHostCommand('forward')), 'forward taken');
  Assert.IsTrue(WaitFor(function: Boolean begin Result:= LoadedCount('r2') > 1 end, WAIT_MS * 2), 'forward reloaded r2');
  Pid:= FPanel.HostProcessId;
  H:= OpenProcess(SYNCHRONIZE, False, Pid);
  try
    FreeAndNil(FForm);
    Assert.AreEqual(Cardinal(WAIT_OBJECT_0), WaitForSingleObject(H, WAIT_MS), 'host gone after the panel is freed');
  finally
    CloseHandle(H);
  end;
end;

procedure TChartHostDriverTests.RealHostWithoutRuntimeExits3;
var
  Exe: string;
begin
  Exe:= RealHost;
  if Exe = '' then
  begin
    Assert.Pass('skipped: DRAGLINT_CHART_REAL_HOST is not set');
    Exit;
  end;
  SetEnvironmentVariable('DRAGLINT_VIEW_NO_RUNTIME', '1');  { VIEWHOST's switch: behave as if WebView2 were missing }
  try
    Assert.IsTrue(FPanel.Launch(Exe, MakeBundle('r3'), GetCurrentProcessId), 'launch');
  finally
    SetEnvironmentVariable('DRAGLINT_VIEW_NO_RUNTIME', nil);
  end;
  Assert.IsTrue(WaitFor(function: Boolean begin Result:= FExitCode <> NO_EXIT end, WAIT_MS), 'exit seen');
  Assert.AreEqual(Int64(VIEW_HOST_EXIT_NO_WEBVIEW2), FExitCode);
  Assert.IsTrue(ViewHostExitFallsBack(ClassifyViewHostExit(Cardinal(FExitCode))), 'the frame falls back to the browser');
end;

procedure TChartHostDriverTests.RealHostRefusedStartShowsItsReason;
const
  FOLDER_ENV = 'WEBVIEW2_USER_DATA_FOLDER';  { WebView2's own variable; it wins over the folder per viewer }
  ARGUMENTS_ENV = 'WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS';
begin
  var Exe: string:= RealHost;
  if Exe = '' then
  begin
    Assert.Pass('skipped: DRAGLINT_CHART_REAL_HOST is not set');
    Exit;
  end;
  FForm2:= TForm.CreateNew(nil);
  FForm2.SetBounds(0, 0, PANEL_W, PANEL_H);
  var First: TChartHostPanel:= TChartHostPanel.Create(FForm2);
  First.Parent:= FForm2;
  First.OnChartEvent:= HandleEvent;
  FForm2.Show;
  { WebView2 refuses a second browser with other arguments in one folder }
  SetEnvironmentVariable(FOLDER_ENV, PChar(TPath.Combine(FWork, 'one')));
  try
    SetEnvironmentVariable(ARGUMENTS_ENV, '--lang=de');
    Assert.IsTrue(First.Launch(Exe, MakeBundle('w1'), GetCurrentProcessId), 'launch of the first');
    Assert.IsTrue(WaitFor(function: Boolean begin Result:= LoadedCount('w1') > 0 end, WAIT_MS * 3), 'the first shows its page');
    SetEnvironmentVariable(ARGUMENTS_ENV, '--lang=fr');
    Assert.IsTrue(FPanel.Launch(Exe, MakeBundle('w2'), GetCurrentProcessId), 'launch of the second');
    Assert.IsTrue(WaitFor(function: Boolean begin Result:= FExitCode <> NO_EXIT end, WAIT_MS * 3), 'exit seen');
  finally
    SetEnvironmentVariable(ARGUMENTS_ENV, nil);
    SetEnvironmentVariable(FOLDER_ENV, nil);
  end;
  Assert.AreEqual(Int64(VIEW_HOST_EXIT_WEBVIEW_FAILED), FExitCode, FPanel.LastHostError);
  var Shown: string:= ViewHostExitMessage(Cardinal(FExitCode), FPanel.LastHostError);
  Assert.Contains(Shown, 'The viewer says: WebView2 ');
  Assert.Contains(Shown, 'is installed but did not start: 0x8');
end;

initialization
  TDUnitX.RegisterTestFixture(TChartHostDriverTests);

end.
