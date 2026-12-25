unit DLT.T5cs4.V160Chartframe;

/// <summary>Twin of tests\plugin\run_v160_chartframe.ps1: the 22 pure cases of tests\chartframe\ChartHostTests.Cases (ported verbatim apart from the fixture name and the t5cs4 category), linked in-process over src\delphi-plugin\DragLint.Plugin.ChartHost.pas -- the viewer host command line, the BUNDLE line, the WM_COPYDATA JSON both ways, tabs, exit codes.</summary>
/// <remarks>25 tests: the 22 pure cases in-process, plus three checks of the runner's own steps run as a child build (TDLT5cs4ChartHostDriverTests): StubViewHost.dpr + ChartHostTests.dpr build with dcc64 (the 14 ChartHostTests.Driver cases, TChartHostPanel against the stub host, run inside that child exe -- 3 of them against the built drag-lint-view.exe), the child's summary is exit 0 with at least 36 passed and 0 failed, and no StubViewHost process is left. Category t5cs4.</remarks>

{ DragLint.Plugin.ChartHost, the IDE-free half of the drag-lint Chart panel (1.60 CHARTFRAME): the host command line
  (CONTRACTS.md section 2), the BUNDLE line of an ask answer, the WM_COPYDATA JSON of section 2.1 both ways (as
  VIEWHOST's DRagLint.ViewHost.Bridge and the viewer page write it), the plugin-owned tab list, the exit codes and the
  open-source pipe message. }

interface

uses
  DUnitX.TestFramework
  ;

type
  /// <summary>tests\chartframe\ChartHostTests.Cases: the IDE-free half of the Chart panel (DragLint.Plugin.ChartHost).</summary>
  [TestFixture]  // dl:ok high-response@52dd -- REVIEWED 2026-12-07 DTEST5C: ported DUnitX fixture (tests\chartframe\ChartHostTests.Cases): one class per the original, kept identical
  [Category('t5cs4')]
  TDLT5cs4ChartHostPureTests = class
  public
    [Test] procedure CmdLineCarriesAllThreeFlags;
    [Test] procedure CmdLineDropsTrailingBackslashAndZeroPid;
    [Test] procedure BundleLineIsFoundAmongTheAnswer;
    [Test] procedure NoBundleLineGivesEmpty;
    [Test] procedure IndexHtmlOfFolderAndOfFile;
    [Test] procedure FileUrlBecomesAPath;
    [Test] procedure PluginCommandsHaveTheBridgeShape;
    [Test] procedure PagePostWrapsOneObject;
    [Test] procedure PageOpenAndRecentreDecode;
    [Test] procedure DraglintLinkDecodesAsOpen;
    [Test] procedure TabAndCloseAndReadyDecode;
    [Test] procedure HostEventsDecode;
    [Test] procedure AttachedRoundTrips;
    [Test] procedure BadMessagesAreRefused;
    [Test] procedure TabsAddActivateReplace;
    [Test] procedure ClosingTheActiveTabActivatesANeighbour;
    [Test] procedure TabsFollowTheLoadedUrl;
    [Test] procedure TabsJsonIsWhatThePageDraws;
    [Test] procedure TabsAreCapped;
    [Test] procedure ExitCodesClassify;
    [Test] procedure NoWebView2MessageNamesTheRuntime;
    [Test] procedure OpenSourceMessageShape;
  end;

  /// <summary>The runner's own steps: build the stub host and the DUnitX test exe with dcc64, run it (TChartHostPanel against StubViewHost.exe: the Driver cases), require the 35-test summary and no stub host left.</summary>
  [TestFixture]
  [Category('t5cs4')]
  TDLT5cs4ChartHostDriverTests = class
  strict private
    FWork: string;
    FBuildOk: Boolean;
    FBuildNote: string;
    FRunCode: Integer;
    FRunOut: string;
    FLeft: Integer;
  public
    /// <summary>Builds both programs, runs the test exe once, counts leftover stub hosts.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the build folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The runner's compile step: stub host and test exe both build.</summary>
    [Test] procedure StubAndTestsBuild;
    /// <summary>The runner's result steps: exit 0, summary with at least 36 passed and 0 failed.</summary>
    [Test] procedure DriverCasesAllPass;
    /// <summary>The runner's last step: no StubViewHost process is left running.</summary>
    [Test] procedure NoStubHostLeft;
  end;
implementation

uses
  Winapi.Windows,
  Winapi.TlHelp32,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.BuiltExes,
  DLT.Temp,
  DRagLint.ViewHost.UserData,
  System.SysUtils
  , System.JSON
  , DragLint.Plugin.ChartHost
  ;

const
  EXE = 'C:\dl\drag-lint-view.exe';  // dl:ok hardcoded-absolute-path@f5a7 -- synthetic test input, reaches no filesystem call
  BUNDLE_DIR = 'C:\T\ask\butterfly-1';  // dl:ok hardcoded-absolute-path@af59 -- synthetic test input, reaches no filesystem call
  BUNDLE_DIR2 = 'C:\T\ask\deps-2';  // dl:ok hardcoded-absolute-path@f40b -- synthetic test input, reaches no filesystem call
  SRC_FILE = 'C:\src\Unit1.pas';  // dl:ok hardcoded-absolute-path@f644 -- synthetic test input, reaches no filesystem call
  HWND_VALUE = 132456;
  PID_VALUE = 4242;
  SRC_LINE = 17;

function ParseObj(const pJson: string): TJSONObject;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  if V is not TJSONObject then
  begin
    V.Free;
    Assert.Fail('not one JSON object: ' + pJson);
  end;
  Result:= TJSONObject(V);
end;

procedure TDLT5cs4ChartHostPureTests.CmdLineCarriesAllThreeFlags;
begin
  Assert.AreEqual('"' + EXE + '" --parent-hwnd 132456 --parent-pid 4242 --bundle "' + BUNDLE_DIR + '"',
    BuildViewHostCmdLine(EXE, HWND_VALUE, PID_VALUE, BUNDLE_DIR));
end;

procedure TDLT5cs4ChartHostPureTests.CmdLineDropsTrailingBackslashAndZeroPid;
begin
  Assert.AreEqual('"' + EXE + '" --parent-hwnd 132456 --bundle "' + BUNDLE_DIR + '"',
    BuildViewHostCmdLine(EXE, HWND_VALUE, 0, BUNDLE_DIR + '\'));
end;

procedure TDLT5cs4ChartHostPureTests.BundleLineIsFoundAmongTheAnswer;
const
  ANSWER = 'Who calls X (drag-lint report butterfly) for X, asked on 2026-11-29 20:00, engine 1.59.0-alpha.'#13#10 +
    'COMMAND drag-lint ask butterfly --target X'#13#10 +
    '  BUNDLE ' + BUNDLE_DIR + '  '#13#10 +
    'INDEX C:\db.sqlite'#13#10 +
    'BUNDLE C:\second';
begin
  Assert.AreEqual(BUNDLE_DIR, ParseAskBundleDir(ANSWER), 'the first BUNDLE line, trimmed');
end;

procedure TDLT5cs4ChartHostPureTests.NoBundleLineGivesEmpty;
begin
  Assert.AreEqual('', ParseAskBundleDir('ask-report: refused'#13#10'BUNDLED nothing'));
  Assert.AreEqual('', ParseAskBundleDir(''));
end;

procedure TDLT5cs4ChartHostPureTests.IndexHtmlOfFolderAndOfFile;
begin
  Assert.AreEqual(BUNDLE_DIR + '\index.html', BundleIndexHtml(BUNDLE_DIR));
  Assert.AreEqual(BUNDLE_DIR + '\index.html', BundleIndexHtml(BUNDLE_DIR + '\'));
  Assert.AreEqual(BUNDLE_DIR + '\page.HTML', BundleIndexHtml(BUNDLE_DIR + '\page.HTML'));
  Assert.AreEqual('', BundleIndexHtml(''));
end;

procedure TDLT5cs4ChartHostPureTests.FileUrlBecomesAPath;
begin
  Assert.AreEqual('C:\T\my ask\index.html', FileUrlToPath('file:///C:/T/my%20ask/index.html'));  // dl:ok hardcoded-absolute-path@ec30 -- synthetic test input, reaches no filesystem call
  Assert.AreEqual('', FileUrlToPath('https://example.org/x'), 'not a file: URL');
end;

procedure TDLT5cs4ChartHostPureTests.PluginCommandsHaveTheBridgeShape;
var
  O: TJSONObject;
begin
  O:= ParseObj(EncodeNavigate(BUNDLE_DIR));
  try
    Assert.AreEqual(1, O.GetValue<Integer>('v'));
    Assert.AreEqual('navigate', O.GetValue<string>('kind'));
    Assert.AreEqual(BUNDLE_DIR, O.GetValue<string>('bundle'));
  finally
    O.Free;
  end;
  Assert.AreEqual('{"v":1,"kind":"back"}', EncodeHostCommand('back'));
  Assert.AreEqual('{"v":1,"kind":"close"}', EncodeHostCommand('close'));
end;

procedure TDLT5cs4ChartHostPureTests.PagePostWrapsOneObject;
var
  O: TJSONObject;
begin
  O:= ParseObj(EncodePagePost('{"v":1,"kind":"tabs","tabs":[],"active":""}'));
  try
    Assert.AreEqual('post', O.GetValue<string>('kind'));
    Assert.AreEqual('tabs', O.GetValue<TJSONObject>('message').GetValue<string>('kind'));
  finally
    O.Free;
  end;
  Assert.AreEqual('', EncodePagePost('[1]'), 'a page message is one object');
  Assert.AreEqual('', EncodePagePost('not json'));
end;

procedure TDLT5cs4ChartHostPureTests.PageOpenAndRecentreDecode;
var
  D: TChartEvent;
begin
  { what the page posts (viewer.js post() adds v:1); the host relays it verbatim; extra members are ignored }
  Assert.IsTrue(DecodeChartEvent('{"kind":"open","file":"C:\\src\\Unit1.pas","line":17,"v":1,"extra":true}', D));
  Assert.AreEqual(Ord(cekOpen), Ord(D.Kind));
  Assert.AreEqual(SRC_FILE, D.FileName);
  Assert.AreEqual(SRC_LINE, D.Line);
  Assert.IsTrue(DecodeChartEvent('{"kind":"recentre","question":"butterfly","target":"Unit1.TFoo.Bar","v":1}', D));
  Assert.AreEqual(Ord(cekRecentre), Ord(D.Kind));
  Assert.AreEqual('butterfly', D.Question);
  Assert.AreEqual('Unit1.TFoo.Bar', D.Target);
end;

procedure TDLT5cs4ChartHostPureTests.DraglintLinkDecodesAsOpen;
var
  D: TChartEvent;
begin
  { an old bundle in the panel: the host cancels the draglint: navigation and sends the link }
  Assert.IsTrue(DecodeChartEvent('{"v":1,"kind":"link","uri":"draglint://open?file=C%3A%5Csrc%5CUnit1.pas&line=17"}', D));
  Assert.AreEqual(Ord(cekOpen), Ord(D.Kind));
  Assert.AreEqual(SRC_FILE, D.FileName);
  Assert.AreEqual(SRC_LINE, D.Line);
  Assert.IsFalse(DecodeChartEvent('{"v":1,"kind":"link","uri":"draglint://other?x=1"}', D), 'another link verb');
  Assert.IsFalse(DecodeChartEvent('{"v":1,"kind":"link","uri":"draglint://open?file=C%3A%5Ca.pas"}', D), 'no line');
end;

procedure TDLT5cs4ChartHostPureTests.TabAndCloseAndReadyDecode;
var
  D: TChartEvent;
begin
  Assert.IsTrue(DecodeChartEvent('{"kind":"tab","id":"t2","v":1}', D));
  Assert.AreEqual(Ord(cekTab), Ord(D.Kind));
  Assert.AreEqual('t2', D.Id);
  Assert.IsTrue(DecodeChartEvent('{"kind":"close","id":"t1","v":1}', D));
  Assert.AreEqual(Ord(cekCloseTab), Ord(D.Kind));
  Assert.IsFalse(DecodeChartEvent('{"v":1,"kind":"close"}', D), 'close without id is the parent command, not a tab');
  Assert.IsTrue(DecodeChartEvent('{"kind":"ready","bundle":"Butterfly of X","v":1}', D));
  Assert.AreEqual(Ord(cekReady), Ord(D.Kind));
  Assert.AreEqual('Butterfly of X', D.Text);
end;

procedure TDLT5cs4ChartHostPureTests.HostEventsDecode;
var
  D: TChartEvent;
begin
  { the shapes DRagLint.ViewHost.Bridge.HostEventJson writes }
  Assert.IsTrue(DecodeChartEvent('{"v":1,"kind":"host","event":"attached","hwnd":132456,"pid":4242}', D));
  Assert.AreEqual(Ord(cekAttached), Ord(D.Kind));
  Assert.AreEqual(UInt64(HWND_VALUE), UInt64(D.Hwnd));
  Assert.AreEqual(Cardinal(PID_VALUE), D.Pid);
  Assert.IsTrue(DecodeChartEvent('{"v":1,"kind":"host","event":"loaded","url":"file:///C:/T/x/index.html"}', D));
  Assert.AreEqual(Ord(cekLoaded), Ord(D.Kind));
  Assert.AreEqual('file:///C:/T/x/index.html', D.Text);
  Assert.IsTrue(DecodeChartEvent('{"v":1,"kind":"host","event":"navfail","url":"file:///x","status":7}', D));
  Assert.AreEqual(Ord(cekNavFail), Ord(D.Kind));
  Assert.AreEqual(7, D.Status);  // dl:ok magic-literal@fb73 -- the literal IS the expectation (the wire value / exit code under test)
  Assert.IsTrue(DecodeChartEvent('{"v":1,"kind":"host","event":"error","text":"bad command"}', D));
  Assert.AreEqual(Ord(cekHostError), Ord(D.Kind));
  Assert.AreEqual('bad command', D.Text);
  Assert.IsFalse(DecodeChartEvent('{"v":1,"kind":"host","event":"attached","hwnd":0}', D), 'attached needs a window');
end;

procedure TDLT5cs4ChartHostPureTests.AttachedRoundTrips;
var
  E, D: TChartEvent;
begin
  E:= Default(TChartEvent);
  E.Kind:= cekAttached;
  E.Hwnd:= HWND_VALUE;
  E.Pid:= PID_VALUE;
  Assert.IsTrue(DecodeChartEvent(EncodeChartEvent(E), D));
  Assert.AreEqual(UInt64(HWND_VALUE), UInt64(D.Hwnd));
  Assert.AreEqual('', EncodeChartEvent(Default(TChartEvent)), 'cekNone encodes to nothing');
end;

procedure TDLT5cs4ChartHostPureTests.BadMessagesAreRefused;
var
  D: TChartEvent;
begin
  Assert.IsFalse(DecodeChartEvent('', D), 'empty');
  Assert.IsFalse(DecodeChartEvent('not json', D), 'not JSON');
  Assert.IsFalse(DecodeChartEvent('[1,2]', D), 'not an object');
  Assert.IsFalse(DecodeChartEvent('{"kind":"open","file":"C:\\a.pas","line":1}', D), 'no version');
  Assert.IsFalse(DecodeChartEvent('{"v":2,"kind":"open","file":"C:\\a.pas","line":1}', D), 'other version');
  Assert.IsFalse(DecodeChartEvent('{"v":1,"kind":"open","line":1}', D), 'open without file');
  Assert.IsFalse(DecodeChartEvent('{"v":1,"kind":"open","file":"C:\\a.pas","line":0}', D), 'line 0');
  Assert.IsFalse(DecodeChartEvent('{"v":1,"kind":"open","file":"C:\\a.pas","line":"7"}', D), 'line as text');
  Assert.IsFalse(DecodeChartEvent('{"v":1,"kind":"recentre","question":"butterfly"}', D), 'recentre without target');
  Assert.IsFalse(DecodeChartEvent('{"v":1,"kind":"stats","n":3}', D), 'a kind the plugin does not take');
  Assert.AreEqual(Ord(cekNone), Ord(D.Kind), 'a refused message leaves the default record');
end;

procedure TDLT5cs4ChartHostPureTests.TabsAddActivateReplace;
var
  Tabs: TChartTabs;
  B: string;
begin
  Tabs:= TChartTabs.Create;
  try
    Assert.AreEqual('t1', Tabs.Add(BUNDLE_DIR, 'one'));
    Assert.AreEqual('t2', Tabs.Add(BUNDLE_DIR2, 'two'));
    Assert.AreEqual('t2', Tabs.ActiveId, 'a new tab is active');
    Assert.IsTrue(Tabs.Activate('t1', B));
    Assert.AreEqual(BUNDLE_DIR, B);
    Assert.AreEqual('t1', Tabs.ActiveId);
    Assert.IsFalse(Tabs.Activate('t9', B), 'unknown id');
    Tabs.ReplaceActive(BUNDLE_DIR2 + 'r', 'one recentred');
    Assert.IsTrue(Tabs.Activate('t1', B));
    Assert.AreEqual(BUNDLE_DIR2 + 'r', B, 'a recentre replaces the active tab''s bundle');
    Assert.AreEqual(2, Tabs.Count);
  finally
    Tabs.Free;
  end;
end;

procedure TDLT5cs4ChartHostPureTests.ClosingTheActiveTabActivatesANeighbour;
var
  Tabs: TChartTabs;
  B: string;
begin
  Tabs:= TChartTabs.Create;
  try
    Tabs.Add('A', 'a');
    Tabs.Add('B', 'b');
    Tabs.Add('C', 'c');
    Assert.IsTrue(Tabs.Close('t1', B), 'close an inactive tab');
    Assert.AreEqual('', B, 'the active tab did not change');
    Assert.AreEqual('t3', Tabs.ActiveId);
    Assert.IsTrue(Tabs.Close('t3', B));
    Assert.AreEqual('B', B, 'the left neighbour');
    Assert.AreEqual('t2', Tabs.ActiveId);
    Assert.IsTrue(Tabs.Close('t2', B));
    Assert.AreEqual('', B, 'no tab left');
    Assert.AreEqual('', Tabs.ActiveId);
    Assert.IsFalse(Tabs.Close('t2', B), 'already closed');
  finally
    Tabs.Free;
  end;
end;

procedure TDLT5cs4ChartHostPureTests.TabsFollowTheLoadedUrl;
var
  Tabs: TChartTabs;
begin
  Tabs:= TChartTabs.Create;
  try
    Tabs.Add('C:\T\a', 'a');  // dl:ok hardcoded-absolute-path@97d2 -- synthetic test input, reaches no filesystem call
    Tabs.Add('C:\T\b', 'b');  // dl:ok hardcoded-absolute-path@b75b -- synthetic test input, reaches no filesystem call
    Assert.IsTrue(Tabs.ActivateByUrl('file:///C:/T/a/index.html'), 'back landed on tab a');
    Assert.AreEqual('t1', Tabs.ActiveId);
    Assert.IsFalse(Tabs.ActivateByUrl('file:///C:/T/zzz/index.html'), 'a page no tab shows now');
    Assert.AreEqual('t1', Tabs.ActiveId, 'unchanged');
  finally
    Tabs.Free;
  end;
end;

procedure TDLT5cs4ChartHostPureTests.TabsJsonIsWhatThePageDraws;
var
  Tabs: TChartTabs;
  O: TJSONObject;
begin
  Tabs:= TChartTabs.Create;
  try
    Tabs.Add(BUNDLE_DIR, 'one');
    Tabs.Add(BUNDLE_DIR2, 'two');
    O:= ParseObj(Tabs.TabsJson);
    try
      { viewer.js: m.v === VIEWER && m.kind === 'tabs'; list[i].id / .title; m.active }
      Assert.AreEqual(1, O.GetValue<Integer>('v'));
      Assert.AreEqual('tabs', O.GetValue<string>('kind'));
      Assert.AreEqual('t2', O.GetValue<string>('active'));
      var A: TJSONArray:= O.GetValue<TJSONArray>('tabs');
      Assert.AreEqual(2, A.Count);
      Assert.AreEqual('t1', TJSONObject(A.Items[0]).GetValue<string>('id'));
      Assert.AreEqual('one', TJSONObject(A.Items[0]).GetValue<string>('title'));
    finally
      O.Free;
    end;
  finally
    Tabs.Free;
  end;
end;

procedure TDLT5cs4ChartHostPureTests.TabsAreCapped;
var
  Tabs: TChartTabs;
  B: string;
begin
  Tabs:= TChartTabs.Create;
  try
    for var I: Integer:= 1 to MAX_CHART_TABS + 1 do Tabs.Add('b' + IntToStr(I), 't');
    Assert.AreEqual(MAX_CHART_TABS, Tabs.Count);
    Assert.IsFalse(Tabs.Activate('t1', B), 'the oldest tab went');
    Assert.IsTrue(Tabs.Activate('t2', B), 'the next one stayed');
  finally
    Tabs.Free;
  end;
end;

procedure TDLT5cs4ChartHostPureTests.ExitCodesClassify;
begin
  Assert.AreEqual(Ord(vheClosed), Ord(ClassifyViewHostExit(0)));
  Assert.AreEqual(Ord(vheNotImplemented), Ord(ClassifyViewHostExit(1)));
  Assert.AreEqual(Ord(vheUsage), Ord(ClassifyViewHostExit(2)));
  Assert.AreEqual(Ord(vheNoWebView2), Ord(ClassifyViewHostExit(3)));  // dl:ok magic-literal@dfe7 -- the literal IS the expectation (the wire value / exit code under test)
  Assert.AreEqual(Ord(vheEmbedTimeout), Ord(ClassifyViewHostExit(VIEW_HOST_EXIT_EMBED_TIMEOUT)));
  Assert.AreEqual(Ord(vheOther), Ord(ClassifyViewHostExit($C0000005)));
  Assert.IsFalse(ViewHostExitFallsBack(vheClosed), 'a closed host is not a failure');
  for var K: TViewHostExit:= vheNotImplemented to High(TViewHostExit) do
    Assert.IsTrue(ViewHostExitFallsBack(K), 'every failure falls back to the browser');
end;

procedure TDLT5cs4ChartHostPureTests.NoWebView2MessageNamesTheRuntime;
begin
  Assert.Contains(ViewHostExitMessage(VIEW_HOST_EXIT_NO_WEBVIEW2), 'WebView2 Runtime');
  Assert.Contains(ViewHostExitMessage($C0000005), 'C0000005', 'an unknown code is shown in hex');
  Assert.AreNotEqual('', ViewHostExitMessage(VIEW_HOST_EXIT_NOT_IMPLEMENTED));
end;

procedure TDLT5cs4ChartHostPureTests.OpenSourceMessageShape;
begin
  Assert.AreEqual(SRC_FILE + #9'17'#10, OpenSourceMessage(SRC_FILE, SRC_LINE));
  Assert.AreEqual('', OpenSourceMessage('', SRC_LINE), 'no file');
  Assert.AreEqual('', OpenSourceMessage('C:\a'#9'b.pas', SRC_LINE), 'a TAB would split the message');  // dl:ok hardcoded-absolute-path@8227 -- synthetic test input, reaches no filesystem call
  Assert.AreEqual('', OpenSourceMessage(SRC_FILE, 0), 'line below 1');
end;

const
  DCC64 = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\dcc64.exe';  // dl:ok hardcoded-absolute-path@2bb0 -- REVIEWED 2026-12-23 PS25-10: the installed Delphi compiler, as the runner's rsvars call; the build check fails (not skips) without it
  DUNITX_LIB = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\lib\win64\release';  // dl:ok hardcoded-absolute-path@6be2 -- REVIEWED 2026-12-23 PS25-10: the runner's -U path for the DUnitX units
  BUILD_TIMEOUT_MS = 300000;
  RUN_TIMEOUT_MS = 300000;
  MIN_PASSED = 36;  { the runner's pin: 22 pure + 11 driver cases, + 3 driver cases of 2.7 }
  REAL_HOST_ENV = 'DRAGLINT_CHART_REAL_HOST';
  WIDE_PATH = 32767;

const
  QUERY_LIMITED = $1000;  { PROCESS_QUERY_LIMITED_INFORMATION; not in Winapi.Windows }

function QueryFullProcessImageNameW(hProcess: THandle; dwFlags: DWORD; lpExeName: PWideChar; lpdwSize: PDWORD): BOOL; stdcall; external kernel32;

{ whether the process runs an exe of this folder; False when it cannot be asked }
function RunsFrom(pPid: DWORD; const pFolder: string): Boolean;
begin
  Result:= False;
  var Proc: THandle:= OpenProcess(QUERY_LIMITED, False, pPid);
  if Proc = 0 then
    Exit;
  try
    var Buf: string:= StringOfChar(#0, WIDE_PATH);
    var Len: DWORD:= WIDE_PATH;
    if QueryFullProcessImageNameW(Proc, 0, PChar(Buf), @Len) then
      Result:= SameText(ExtractFileName(ExtractFileDir(Copy(Buf, 1, Len))), ExtractFileName(ExcludeTrailingPathDelimiter(pFolder)));
  finally
    CloseHandle(Proc);
  end;
end;

{ the stub hosts of this run only: other test runs on the machine start StubViewHost.exe too }
function CountStubHosts(const pFolder: string): Integer;
begin
  Result:= 0;
  var Snap: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then
  begin
    Exit;
  end;
  try
    var Ent: TProcessEntry32;
    Ent.dwSize:= SizeOf(Ent);
    var More: Boolean:= Process32First(Snap, Ent);
    while More do
    begin
      if SameText(string(Ent.szExeFile), 'StubViewHost.exe') and RunsFrom(Ent.th32ProcessID, pFolder) then
      begin
        Inc(Result);
      end;
      More:= Process32Next(Snap, Ent);
    end;
  finally
    CloseHandle(Snap);
  end;
end;

procedure TDLT5cs4ChartHostDriverTests.SetupFixture;
begin
  FWork:= TDLTemp.NewTestDir('t5cs4chartframe', 'build');
  TDirectory.CreateDirectory(TPath.Combine(FWork, 'dcu'));
  var Src: string:= TDLPaths.Repo('tests\chartframe');
  var Common: TArray<string>:= ['-B', '-Q', '-NSSystem;Winapi;System.Win;Vcl', '-U' + DUNITX_LIB, '-E' + FWork, '-N0' + TPath.Combine(FWork, 'dcu')];
  var Stub: TDLProcResult:= TDLProcess.Run(DCC64, Common + ['StubViewHost.dpr'], Src, BUILD_TIMEOUT_MS);
  var Tests: TDLProcResult:= TDLProcess.Run(DCC64, Common + ['ChartHostTests.dpr'], Src, BUILD_TIMEOUT_MS);
  var Exe: string:= TPath.Combine(FWork, 'ChartHostTests.exe');
  FBuildOk:= (Stub.ExitCode = 0) and (Tests.ExitCode = 0) and TFile.Exists(Exe) and TFile.Exists(TPath.Combine(FWork, 'StubViewHost.exe'));
  FBuildNote:= 'stub exit ' + IntToStr(Stub.ExitCode) + ', tests exit ' + IntToStr(Tests.ExitCode);
  FRunCode:= -1;
  if not FBuildOk then
  begin
    Exit;
  end;
  { the real-host cases run the built viewer, in a WebView2 folder of the test }
  var Host: string:= TPath.Combine(FWork, 'drag-lint-view.exe');
  TFile.Copy(ViewHostExe, Host);
  TFile.Copy(TDLPaths.Repo('third_party\webview2\x64\WebView2Loader.dll'), TPath.Combine(FWork, 'WebView2Loader.dll'));
  Winapi.Windows.SetEnvironmentVariable(REAL_HOST_ENV, PChar(Host));
  Winapi.Windows.SetEnvironmentVariable(ENV_VIEW_USER_DATA, PChar(TPath.Combine(FWork, 'webview2')));
  var R: TDLProcResult:= TDLProcess.Run(Exe, [], FWork, RUN_TIMEOUT_MS);
  Winapi.Windows.SetEnvironmentVariable(REAL_HOST_ENV, nil);
  Winapi.Windows.SetEnvironmentVariable(ENV_VIEW_USER_DATA, nil);
  FRunCode:= R.ExitCode;
  FRunOut:= R.Both;
  FLeft:= CountStubHosts(FWork);
end;

procedure TDLT5cs4ChartHostDriverTests.TearDownFixture;
begin
  if FWork <> '' then
  begin
    TDLTemp.DeleteTree(FWork);
  end;
end;

procedure TDLT5cs4ChartHostDriverTests.StubAndTestsBuild;
begin
  Assert.IsTrue(FBuildOk, FBuildNote);
end;

procedure TDLT5cs4ChartHostDriverTests.DriverCasesAllPass;
begin
  Assert.AreEqual(0, FRunCode, 'ChartHostTests.exe exit code: ' + FRunOut);
  var M: TMatch:= TRegEx.Match(FRunOut, '(\d+) passed, 0 failed');
  Assert.IsTrue(M.Success, 'no pass/fail summary in the output: ' + FRunOut);
  Assert.IsTrue(StrToInt(M.Groups[1].Value) >= MIN_PASSED, 'only ' + M.Groups[1].Value + ' tests ran (expected ' + IntToStr(MIN_PASSED) + ')');
end;

procedure TDLT5cs4ChartHostDriverTests.NoStubHostLeft;
begin
  Assert.IsTrue(FBuildOk, 'nothing ran: ' + FBuildNote);
  Assert.IsTrue(FLeft <= 0, IntToStr(FLeft) + ' StubViewHost process(es) left running');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5cs4ChartHostPureTests);
  TDUnitX.RegisterTestFixture(TDLT5cs4ChartHostDriverTests);

end.
