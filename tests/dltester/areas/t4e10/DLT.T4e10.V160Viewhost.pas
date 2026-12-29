unit DLT.T4e10.V160Viewhost;

/// <summary>Twin of run_v160_viewhost.ps1: v160 VIEWHOST, drag-lint-view.exe, the WebView2 host the IDE plugin docks into its chart frame (CONTRACTS v160 section 2). tests\autotest\view-host-driver\ViewHostParent.dpr (built gated with dcc64 into the scratch folder) plays the IDE. Checks: usage exits U1-U7, runtime-missing R1/R2, host mode H1-H12 (attached, docked, loaded, ready relayed, one link message, open relayed, host -> page post, navigate / back / forward, resize, bad navigate refused, parent dies -> exit 0), close C1, early post N1, sender check S1/S2, parent-pid watch P1/P2.</summary>
/// <remarks>The runner needs the built host (src\tools\view-host\Win64\Debug\drag-lint-view.exe) and the x64 WebView2Loader.dll (env DRAGLINT_WEBVIEW2_LOADER or third_party\webview2\x64). The runner exits 2 (FATAL) when the host exe is missing; the twin instead builds it once through TT4eDcc.MsBuild (gated, Debug Win64, output in the gitignored tree folder) and only then fails the same FATAL.
/// The runner's switches: -HostExe = env DLTESTER_VIEW_HOST_EXE (a missing file is the FATAL, nothing is built), -Loader = env DRAGLINT_WEBVIEW2_LOADER, -DriverTimeoutMs = env DLTESTER_VIEW_DRIVER_TIMEOUT_MS, -Work = env DLTESTER_TEMP (DLTESTER_KEEP_TEMP=1 keeps a failed run).
/// Every window opens on a private desktop, and the hosts get a LOCALAPPDATA of their own: all hosts of one user share the WebView2 browser of %LOCALAPPDATA%\drag-lint\view-host.WebView2, and a host cannot join a browser that runs on another desktop (exit 3), e.g. the one of an open IDE.
/// Processes are stopped only through a handle this run holds: its own children, and a host whose parent IS the driver it started, never by image name (X1, X2). 29 checks + X1, X2 = 31 tests. Category t4e10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v160_viewhost.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e10')]
  TDLT4e10V160ViewhostTest = class
  strict private
    FRec: TC4Rec;
    procedure RunChecks;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e10ViewhostCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Diagnostics,
  System.RegularExpressions,
  System.Generics.Collections,
  Winapi.Windows,
  Winapi.TlHelp32,
  DLT.GuiDriver,
  DLT.GuiStop,
  DLT.Process,
  DLT.Paths,
  DLT.Temp,
  DLT.T4e.Dcc,
  DLT.T4e10.Common;

const
  USAGE_MAX_MS = 10000;
  USAGE_TIMEOUT_MS = 20000;
  DRIVER_TIMEOUT_MS = 90000;
  STEPS_BEFORE_B = 5; { the answers waited for before the way to page B: attached, loaded, link, open, echo }
  DRIVER_SLACK_MS = 30000;
  HOSTPID_WAIT_MS = 20000;
  POLL_MS = 100;
  EXIT_WAIT_MS = 5000;
  SETTLE_MS = 2500;
  PING_COUNT = '120';
  HOST_REL = 'src\tools\view-host\Win64\Debug\drag-lint-view.exe';
  HOST_DPROJ = 'src\tools\view-host\drag-lint-view.dproj';
  VIEW_EXE = 'drag-lint-view.exe';
  HOST_ENV = 'DLTESTER_VIEW_HOST_EXE';
  LAD_ENV = 'LOCALAPPDATA';
  UDF_DELETE_TRIES = 150;  // 200 ms apart
  TIMEOUT_ENV = 'DLTESTER_VIEW_DRIVER_TIMEOUT_MS';
  LOADER_REL = 'third_party\webview2\x64\WebView2Loader.dll';
  BRIDGE = 'var host=window.chrome&&window.chrome.webview;';
  C_BUILD = 'driver builds (dcc64)';
  C_U1 = 'U1 no arguments -> exit 2';
  C_U2 = 'U2 unknown argument -> exit 2';
  C_U3 = 'U3 --bundle given twice -> exit 2';
  C_U4 = 'U4 flag with no value -> exit 2';
  C_U5 = 'U5 --parent-hwnd not a number -> exit 2';
  C_U6 = 'U6 --parent-pid negative -> exit 2';
  C_U7 = 'U7 bundle missing -> exit 2';
  C_R1 = 'R1 DRAGLINT_VIEW_NO_RUNTIME=1 -> exit 3';
  C_R2 = 'R2 no WebView2Loader.dll beside the exe -> exit 3';
  C_H1 = 'H1 the host announces itself (attached, hwnd + pid)';
  C_H2 = 'H2 docked: GetParent(host) = panel and the host fills the panel';
  C_H3 = 'H3 the bundle loads (loaded event, file: URL of a.html)';
  C_H4 = 'H4 the page ready message is relayed verbatim';
  C_H5 = 'H5 a draglint:// click = ONE link message with its URI, no navigation';
  C_H6 = 'H6 a bridge open message reaches the parent verbatim';
  C_H7 = 'H7 post: parent -> page message arrives (echoed back)';
  C_H8 = 'H8 recentre: navigate to a folder bundle loads its index.html';
  C_H9 = 'H9 back returns to A, forward to B (WebView2 history)';
  C_H10 = 'H10 the host follows a parent resize';
  C_H11 = 'H11 navigate to a missing bundle is refused with an error event';
  C_H12A = 'H12a every expect matched';
  C_H12 = 'H12 the parent dies -> the host exits 0 within 5 s (no orphan)';
  C_C1 = 'C1 close command -> the host exits 0 while the parent lives';
  C_N1 = 'N1 a post before the WebView2 exists -> error event, then the bundle still loads';
  C_S1 = 'S1 no --parent-pid: a foreign window''s close is refused, the host answers on, the panel''s close ends it';
  C_S2 = 'S2 with --parent-pid: another window of the parent process is trusted (close taken, host exits 0)';
  C_P1 = 'P1 the watched process dies -> the host exits 0 within 5 s';
  C_P2 = 'P2 control: with no --parent-pid the same host keeps running';
  C_X1 = 'X1 control: a viewer this run did not start survives the run and its clean-up';
  C_X2 = 'X2 a pid that is not a child of the driver is never adopted';

function Ids: TArray<string>;
begin
  Result:= [C_BUILD, C_U1, C_U2, C_U3, C_U4, C_U5, C_U6, C_U7, C_R1, C_R2, C_H1, C_H2, C_H3, C_H4, C_H5, C_H6, C_H7, C_H8, C_H9, C_H10,
    C_H11, C_H12A, C_H12, C_C1, C_N1, C_S1, C_S2, C_P1, C_P2, C_X1, C_X2];
end;

type
  /// <summary>The host the driver started, opened by the id the driver logged: exit code stays readable after it ends (Process handle of the runner).</summary>
  /// <remarks>Windows may reuse the id of a host that is already gone, so the process is adopted only while its parent is the driver; Kill on a
  /// process that was not adopted does nothing.</remarks>
  THostProc = class
  strict private
    FH: THandle;
  public
    Pid: Cardinal;
    constructor Create(pPid, pParentPid: Cardinal);
    destructor Destroy; override;
    function Valid: Boolean;
    function Exited: Boolean;
    function Code: Integer;
    function WaitExit(pMs: Cardinal): Integer;
    procedure Kill(const pDesktop: string);
  end;

  /// <summary>Rows of a parent-driver log: kind and text per row.</summary>
  TLog = record
    Kinds: TArray<string>;
    Texts: TArray<string>;
    function Of_(const pKind: string): TArray<string>;
  end;

  /// <summary>One driver run of the IDE stand-in.</summary>
  TDriven = record
    Exit: Integer;
    Log: TLog;
    Host: THostProc;
  end;

/// <summary>The id of the process that started pPid; 0 when pPid is not running.</summary>
function ParentOf(pPid: Cardinal): Cardinal;
begin
  Result:= 0;
  var Snap: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then
    Exit;
  try
    var E: TProcessEntry32;
    E.dwSize:= SizeOf(E);
    var More: Boolean:= Process32First(Snap, E);
    while More and (Result = 0) do
    begin
      if E.th32ProcessID = pPid then
        Result:= E.th32ParentProcessID;
      More:= Process32Next(Snap, E);
    end;
  finally
    CloseHandle(Snap);
  end;
end;

constructor THostProc.Create(pPid, pParentPid: Cardinal);
begin
  inherited Create;
  Pid:= pPid;
  FH:= OpenProcess(SYNCHRONIZE or PROCESS_QUERY_INFORMATION or PROCESS_TERMINATE, False, pPid);
  if (FH <> 0) and (ParentOf(pPid) <> pParentPid) then  // the open handle pins the id, so the answer is about this process
  begin
    CloseHandle(FH);
    FH:= 0;
  end;
end;

destructor THostProc.Destroy;
begin
  if FH <> 0 then
    CloseHandle(FH);
  inherited Destroy;
end;

function THostProc.Valid: Boolean;
begin
  Result:= FH <> 0;
end;

function THostProc.Exited: Boolean;
begin
  Result:= (FH <> 0) and (WaitForSingleObject(FH, 0) = WAIT_OBJECT_0);
end;

function THostProc.Code: Integer;
begin
  var C: Cardinal:= 0;
  GetExitCodeProcess(FH, C);
  Result:= Integer(C);
end;

function THostProc.WaitExit(pMs: Cardinal): Integer;
begin
  if FH = 0 then
    Exit(-2);  // dl:ok magic-literal@d32c -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  if WaitForSingleObject(FH, pMs) = WAIT_OBJECT_0 then  // dl:ok ifthen-to-if-expression@bf7e -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin keeps the runner IfThen shape one-to-one
    Result:= Code
  else
    Result:= -1;
end;

procedure THostProc.Kill(const pDesktop: string);
begin
  if (FH <> 0) and (not TDLGuiStop.CloseWindows(FH, Pid, pDesktop)) then
    TerminateProcess(FH, 1);
end;

function TLog.Of_(const pKind: string): TArray<string>;
begin
  Result:= nil;
  for var I: Integer:= 0 to High(Kinds) do
    if Kinds[I] = pKind then
      Result:= Result + [Texts[I]];
end;

type
  /// <summary>State of one twin run.</summary>
  TVh = class
  strict private
    FDocs: TObjectList<TJSONValue>;
    FHosts: TObjectList<THostProc>;
    FBgs: TObjectList<TT4e10Bg>;
    FDesk: TT4e10Desktop;
    FDriverMs: Integer;
  public
    Work, Parent, HostA: string;
    constructor Create;
    destructor Destroy; override;
    procedure Own(pBg: TT4e10Bg);
    function Start(const pExe: string; const pArgs: array of string; const pName: string): TT4e10Bg;
    function RunExe(const pExe: string; const pArgs: array of string; out pMs: Int64): Integer;  // dl:ok feature-envy@eb33 -- REVIEWED 2026-12-23 PS26-03: Run-Exe of the runner; it needs the private desktop and work folder of TVh, the child object is only its handle
    function Drive(const pName: string; const pSteps: TArray<string>): TDriven;
    function Msgs(const pLog: TLog): TArray<TJSONValue>;
    procedure KillAll;
  end;

constructor TVh.Create;
begin
  inherited Create;
  FDocs:= TObjectList<TJSONValue>.Create(True);
  FHosts:= TObjectList<THostProc>.Create(True);
  FBgs:= TObjectList<TT4e10Bg>.Create(True);
  FDesk:= TT4e10Desktop.Create;
  FDriverMs:= StrToIntDef(GetEnvironmentVariable(TIMEOUT_ENV), DRIVER_TIMEOUT_MS);
end;

destructor TVh.Destroy;
begin
  FBgs.Free;
  FHosts.Free;
  FDocs.Free;
  FDesk.Free;
  inherited Destroy;
end;

procedure TVh.Own(pBg: TT4e10Bg);
begin
  FBgs.Add(pBg);
end;

/// <summary>Starts a child on the private desktop; the caller owns it.</summary>
function TVh.Start(const pExe: string; const pArgs: array of string; const pName: string): TT4e10Bg;
begin
  Result:= TT4e10Bg.CreateOn(FDesk.Name, pExe, pArgs, Work, TPath.Combine(Work, pName + '.out.txt'));
end;

/// <summary>The runner's Run-Exe: exit code (-1 = still running at the limit, killed) and elapsed time.</summary>
function TVh.RunExe(const pExe: string; const pArgs: array of string; out pMs: Int64): Integer;
begin
  var Sw: TStopwatch:= TStopwatch.StartNew;
  var B: TT4e10Bg:= Start(pExe, pArgs, 'usage');
  try
    Result:= (if B.WaitFor(USAGE_TIMEOUT_MS) then B.ExitCode else -1);
    pMs:= Sw.ElapsedMilliseconds;
  finally
    B.Free;
  end;
end;

procedure TVh.KillAll;
begin
  for var H: THostProc in FHosts do
    H.Kill(FDesk.Name);
  for var B: TT4e10Bg in FBgs do
    B.Kill;
end;

function TVh.Msgs(const pLog: TLog): TArray<TJSONValue>;
begin
  Result:= nil;
  for var T: string in pLog.Of_('MSG') do
  begin
    var J: TJSONValue:= TJSONObject.ParseJSONValue(T);
    if J = nil then
      Continue;
    FDocs.Add(J);
    Result:= Result + [J];
  end;
end;

function TVh.Drive(const pName: string; const pSteps: TArray<string>): TDriven;  // dl:ok duplicate-code@9d8f -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  var Sf: string:= TPath.Combine(Work, pName + '.steps.txt');
  var Lf: string:= TPath.Combine(Work, pName + '.log.txt');
  TFile.WriteAllText(Sf, string.Join(#13#10, pSteps), TEncoding.ASCII);
  var P: TT4e10Bg:= Start(Parent, [Sf, Lf, FDriverMs.ToString], pName);
  FBgs.Add(P);
  Result.Host:= nil;
  var Deadline: TDateTime:= Now + HOSTPID_WAIT_MS / MSecsPerDay;
  while (Result.Host = nil) and (Now < Deadline) and (not P.HasExited) do
  begin
    var Raw: string:= TT4e10.ReadShared(Lf);
    for var L: string in TT4e10.Lines(Raw) do
      if (Result.Host = nil) and L.Contains(#9 + 'HOSTPID' + #9) then
      begin
        var Parts: TArray<string>:= L.Split([#9]);
        var Pid: Integer:= StrToIntDef(Parts[2], 0);
        if Pid > 0 then
        begin
          var H: THostProc:= THostProc.Create(Cardinal(Pid), P.Pid);
          if H.Valid then
          begin
            FHosts.Add(H);
            Result.Host:= H;
          end
          else
            H.Free;  // dl:ok free-of-owned-item@3029 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin line mirrors the runner; reviewed 1:1 against it
        end;
      end;
    if Result.Host = nil then
      Sleep(POLL_MS);
  end;
  if not P.WaitFor(FDriverMs + DRIVER_SLACK_MS) then
    P.Kill;
  Result.Exit:= P.ExitCode;
  Result.Log.Kinds:= nil;
  Result.Log.Texts:= nil;
  for var L: string in TT4e10.Lines(TT4e10.ReadShared(Lf)) do
  begin
    var T1: Integer:= L.IndexOf(#9);
    var T2: Integer:= (if T1 >= 0 then L.IndexOf(#9, T1 + 1) else -1);
    if T2 < 0 then
      Continue;
    Result.Log.Kinds:= Result.Log.Kinds + [L.Substring(T1 + 1, T2 - T1 - 1)];
    Result.Log.Texts:= Result.Log.Texts + [L.Substring(T2 + 1)];
  end;
end;

function Like(const pText, pWild: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, '^' + TRegEx.Escape(pWild).Replace('\*', '.*') + '$', [roIgnoreCase, roSingleLine]);
end;

function Ev(const pM: TArray<TJSONValue>; const pKind, pEvent: string): TArray<TJSONValue>;
begin
  Result:= nil;
  for var J: TJSONValue in pM do
    if SameText(TT4e10.JsonStr(J, 'kind'), pKind) and ((pEvent = '') or SameText(TT4e10.JsonStr(J, 'event'), pEvent)) then
      Result:= Result + [J];
end;

function Fills(const pText: string): Boolean;
begin
  var M: TMatch:= TRegEx.Match(pText, 'parent=1 host=(\d+)x(\d+) panel=(\d+)x(\d+)');
  Result:= M.Success and (M.Groups[1].Value = M.Groups[3].Value) and (M.Groups[2].Value = M.Groups[4].Value);
end;

procedure UsageChecks(pRec: TC4Rec; pVh: TVh; const pA, pHostB, pWork: string);
begin
  var Names: TArray<string>:= [C_U1, C_U2, C_U3, C_U4, C_U5, C_U6, C_U7];
  var Cases: TArray<TArray<string>>:= [[], ['--bundle', pA, '--colour', 'red'], ['--bundle', pA, '--bundle', pA], ['--bundle', pA, '--parent-pid'],
    ['--parent-hwnd', '12ab', '--bundle', pA], ['--parent-pid', '-5', '--bundle', pA], ['--bundle', TPath.Combine(pWork, 'no-such-bundle')]];
  for var I: Integer:= 0 to High(Names) do
  begin
    var Ms: Int64;
    var Code: Integer:= pVh.RunExe(pVh.HostA, Cases[I], Ms);
    pRec.Add(Names[I], (Code = 2) and (Ms < USAGE_MAX_MS), 'exit=' + Code.ToString + ' ms=' + Ms.ToString);
  end;
  var Ms1: Int64;
  TT4e10.SetEnv('DRAGLINT_VIEW_NO_RUNTIME', '1');
  var C1: Integer;
  try
    C1:= pVh.RunExe(pVh.HostA, ['--bundle', pA], Ms1);
  finally
    TT4e10.SetEnv('DRAGLINT_VIEW_NO_RUNTIME', '');
  end;
  pRec.Add(C_R1, (C1 = 3) and (Ms1 < USAGE_MAX_MS), 'exit=' + C1.ToString + ' ms=' + Ms1.ToString);  // dl:ok magic-literal@ffae -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  var C2: Integer:= pVh.RunExe(pHostB, ['--bundle', pA], Ms1);
  pRec.Add(C_R2, (C2 = 3) and (Ms1 < USAGE_MAX_MS), 'exit=' + C2.ToString + ' ms=' + Ms1.ToString);  // dl:ok magic-literal@2f36 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
end;

procedure HostModeChecks(pRec: TC4Rec; pVh: TVh; const pA, pBdir, pWork: string);  // dl:ok cyclomatic-complexity@7969, data-clump@24da -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: one test method replays a whole runner scenario; splitting it would break the 1:1 map to the runner; REVIEWED 2026-12-08 DTEST4E-LINT: test twin: the same argument group is the runner command line, repeated per scenario
begin
  var NavB: string:= '{"v":1,"kind":"navigate","bundle":' + TJSONString.Create(pBdir).ToJSON + '}';
  var NavBad: string:= '{"v":1,"kind":"navigate","bundle":' + TJSONString.Create(TPath.Combine(pWork, 'nothing-here')).ToJSON + '}';
  var H: TDriven:= pVh.Drive('H', ['launch "' + pVh.HostA + '" "' + pA + '"', 'expect 15000 "attached"', 'embed', 'expect 15000 "loaded"', 'wait 1000',
    // the page clicks its link when it is told to, and the next step waits for what came of it: a page that is left takes a click under way with it
    'send {"v":1,"kind":"post","message":{"kind":"click"}}', 'expect 15000 "link"',
    'send {"v":1,"kind":"post","message":{"kind":"open"}}', 'expect 15000 "open"',
    'send {"v":1,"kind":"post","message":{"kind":"ping","n":7}}', 'expect 5000 "echo"', 'send ' + NavB, 'expect 10000 page-B',
    'send {"v":1,"kind":"back"}', 'expect 10000 page-A', 'send {"v":1,"kind":"forward"}', 'expect 10000 page-B', 'resize 700 450', 'wait 700',
    'embed', 'send ' + NavBad, 'expect 5000 "error"', 'die']);
  var Ex: TArray<string>:= H.Log.Of_('EXPECT');
  var ExOk: Boolean:= Length(Ex) > 0;
  var BadEx: string:= '';
  for var T: string in Ex do
    if not T.StartsWith('ok ') then
    begin
      ExOk:= False;
      BadEx:= BadEx + T + ' | ';
    end;
  var M: TArray<TJSONValue>:= pVh.Msgs(H.Log);
  var Att: TArray<TJSONValue>:= Ev(M, 'host', 'attached');
  pRec.Add(C_H1, (Length(Att) = 1) and (TT4e10.JsonNum(Att[0], 'hwnd') > 0) and (H.Host <> nil) and
    (TT4e10.JsonNum(Att[0], 'pid') = H.Host.Pid), 'attached=' + Length(Att).ToString);  // dl:ok float-equality-comparison@39f6 -- REVIEWED 2026-12-08 DTEST4E-LINT: test assertion compares exact values the runner also compares exactly
  var Em: TArray<string>:= H.Log.Of_('EMBED');
  var Em1: string:= (if Length(Em) >= 1 then Em[0] else '');
  pRec.Add(C_H2, Fills(Em1), Em1);
  var Loaded: TArray<TJSONValue>:= Ev(M, 'host', 'loaded');
  pRec.Add(C_H3, (Length(Loaded) >= 1) and Like(TT4e10.JsonStr(Loaded[0], 'url'), 'file:///*a.html'));
  var ReadyA: Integer:= 0;
  var FirstB: Integer:= -1;
  for var I: Integer:= 0 to High(M) do
    if SameText(TT4e10.JsonStr(M[I], 'kind'), 'ready') then
    begin
      if SameText(TT4e10.JsonStr(M[I], 'bundle'), 'page-A') then
        Inc(ReadyA);
      if (FirstB < 0) and SameText(TT4e10.JsonStr(M[I], 'bundle'), 'page-B') then
        FirstB:= I;
    end;
  pRec.Add(C_H4, ReadyA >= 1);
  var Links: TArray<TJSONValue>:= Ev(M, 'link', '');
  var LinksBeforeB: Integer:= 0;
  for var I: Integer:= 0 to (if FirstB >= 0 then FirstB else Length(M)) - 1 do
    if SameText(TT4e10.JsonStr(M[I], 'kind'), 'link') then
      Inc(LinksBeforeB);
  var NavAway: Integer:= 0;
  for var L: TJSONValue in Loaded do
    if TT4e10.JsonStr(L, 'url').ToLower.StartsWith('draglint:') then
      Inc(NavAway);
  pRec.Add(C_H5, (LinksBeforeB = 1) and (Length(Links) > 0) and Like(TT4e10.JsonStr(Links[0], 'uri'), 'draglint://open?file=*line=42') and
    (NavAway = 0), 'links-before-B=' + LinksBeforeB.ToString);
  var Op: TArray<TJSONValue>:= Ev(M, 'open', '');
  pRec.Add(C_H6, (Length(Op) >= 1) and SameText(TT4e10.JsonStr(Op[0], 'file'), 'U.pas') and (TT4e10.JsonNum(Op[0], 'line') = 42) and  // dl:ok float-equality-comparison@cecf, magic-literal@cecf, large-magic-number@cecf -- REVIEWED 2026-12-08 DTEST4E-LINT: test assertion compares exact values the runner also compares exactly; REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    (TT4e10.JsonNum(Op[0], 'v') = 1));  // dl:ok float-equality-comparison@0f38 -- REVIEWED 2026-12-08 DTEST4E-LINT: test assertion compares exact values the runner also compares exactly
  var Echo: TArray<TJSONValue>:= Ev(M, 'echo', '');
  pRec.Add(C_H7, (Length(Echo) >= 1) and SameText(TT4e10.JsonStr(Echo[0], 'data.kind'), 'ping') and (TT4e10.JsonNum(Echo[0], 'data.n') = 7));  // dl:ok float-equality-comparison@9a4c, magic-literal@9a4c -- REVIEWED 2026-12-08 DTEST4E-LINT: test assertion compares exact values the runner also compares exactly; REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  var Seq: TArray<string>:= nil;
  for var I: Integer:= STEPS_BEFORE_B to High(Ex) do
    if Length(Seq) < 3 then  // dl:ok magic-literal@f6f6 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      Seq:= Seq + [Ex[I]];
  var BundleLoaded: Boolean:= False;
  for var L: TJSONValue in Loaded do
    if Like(TT4e10.JsonStr(L, 'url'), '*bundle%20b/index.html') then
      BundleLoaded:= True;
  pRec.Add(C_H8, (Length(Seq) >= 1) and Like(Seq[0], 'ok *page-B*') and BundleLoaded, string.Join(' | ', Seq));
  pRec.Add(C_H9, (Length(Seq) = 3) and Like(Seq[1], 'ok *page-A*') and Like(Seq[2], 'ok *page-B*'), string.Join(' | ', Seq));  // dl:ok magic-literal@70dc -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  var Em2: string:= (if Length(Em) >= 2 then Em[1] else '');
  pRec.Add(C_H10, Fills(Em2) and (Em2 <> Em1), 'before=' + Em1 + ' after=' + Em2);
  var Err: TArray<TJSONValue>:= Ev(M, 'host', 'error');
  pRec.Add(C_H11, (Length(Err) = 1) and Like(TT4e10.JsonStr(Err[0], 'text'), 'navigate: bundle not found*'));
  pRec.Add(C_H12A, ExOk, BadEx);
  var Code: Integer:= (if H.Host <> nil then H.Host.WaitExit(EXIT_WAIT_MS) else -2);  // dl:ok magic-literal@c3b5 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  pRec.Add(C_H12, Code = 0, 'host exit=' + Code.ToString);
end;

procedure ParentChecks(pRec: TC4Rec; pVh: TVh; const pA: string);
begin
  var Ha: string:= '"' + pVh.HostA + '" "' + pA + '"';
  var C: TDriven:= pVh.Drive('C', ['launch ' + Ha, 'expect 15000 "attached"', 'expect 15000 "loaded"', 'send {"v":1,"kind":"close"}', 'wait 2500', 'quit']);
  var COk: Boolean:= (C.Host <> nil) and C.Host.Exited and (C.Host.Code = 0);
  pRec.Add(C_C1, COk, (if COk then 'exit=0' else 'not exited 0'));
  var N: TDriven:= pVh.Drive('N', ['onattach {"v":1,"kind":"post","message":{"kind":"early"}}', 'launch ' + Ha, 'expect 15000 "attached"',
    'expect 15000 "post: WebView2 is not ready"', 'expect 15000 "loaded"', 'die']);
  var NEx: TArray<string>:= N.Log.Of_('EXPECT');
  var NAllOk: Boolean:= True;
  for var T: string in NEx do
    if not T.StartsWith('ok ') then
      NAllOk:= False;
  var NCode: Integer:= (if N.Host <> nil then N.Host.WaitExit(EXIT_WAIT_MS) else -2);  // dl:ok magic-literal@32ef -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  pRec.Add(C_N1, (Length(NEx) = 3) and NAllOk and (NCode = 0), string.Join(' | ', NEx) + ' host exit=' + NCode.ToString);  // dl:ok magic-literal@aa38 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  var S1: TDriven:= pVh.Drive('S1', ['launch ' + Ha + ' nopid', 'expect 15000 "attached"', 'expect 15000 "loaded"', 'wait 1000',
    'sendforeign {"v":1,"kind":"close"}', 'wait 2500', 'send {"v":1,"kind":"post","message":{"kind":"ping","n":9}}', 'expect 5000 "echo"',
    'send {"v":1,"kind":"close"}', 'wait 2500', 'quit']);
  var Refused: Integer:= 0;
  for var T: string in S1.Log.Of_('STEP') do
    if Like(T, 'send not taken: *"close"*') then
      Inc(Refused);
  var EchoOk: Integer:= 0;
  for var T: string in S1.Log.Of_('EXPECT') do
    if Like(T, 'ok *echo*') then
      Inc(EchoOk);
  var S1Ok: Boolean:= (S1.Host <> nil) and S1.Host.Exited and (S1.Host.Code = 0);
  pRec.Add(C_S1, (Refused = 1) and (EchoOk = 1) and S1Ok, 'refused=' + Refused.ToString + ' echo=' + EchoOk.ToString + ' exited0=' + S1Ok.ToString);
  var S2: TDriven:= pVh.Drive('S2', ['launch ' + Ha, 'expect 15000 "attached"', 'expect 15000 "loaded"', 'sendforeign {"v":1,"kind":"close"}',
    'wait 2500', 'quit']);
  var Taken: Boolean:= True;
  for var T: string in S2.Log.Of_('STEP') do
    if Like(T, 'send not taken: *') then
      Taken:= False;
  var S2Ok: Boolean:= (S2.Host <> nil) and S2.Host.Exited and (S2.Host.Code = 0);
  pRec.Add(C_S2, Taken and S2Ok, 'taken=' + Taken.ToString + ' exited0=' + S2Ok.ToString);
end;

procedure WatchChecks(pRec: TC4Rec; pVh: TVh; const pA: string);
begin
  var Ping: string:= TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\ping.exe');
  var Dummy: TT4e10Bg:= pVh.Start(Ping, ['-n', PING_COUNT, '127.0.0.1'], 'ping');
  pVh.Own(Dummy);
  var DummyPid: Cardinal:= Dummy.Pid;
  var W1: TT4e10Bg:= pVh.Start(pVh.HostA, ['--parent-pid', DummyPid.ToString, '--bundle', pA], 'w1');
  pVh.Own(W1);
  var W0: TT4e10Bg:= pVh.Start(pVh.HostA, ['--bundle', pA], 'w0');
  pVh.Own(W0);
  Sleep(SETTLE_MS);
  var Alive: Boolean:= (not W1.HasExited) and (not W0.HasExited);
  Dummy.Kill;
  var Code1: Integer:= -1;
  if W1.WaitFor(EXIT_WAIT_MS) then
    Code1:= W1.ExitCode;
  pRec.Add(C_P1, Alive and (Code1 = 0) and (DummyPid > 0), 'alive-before=' + Alive.ToString + ' exit=' + Code1.ToString + ' ping pid=' + DummyPid.ToString);
  pRec.Add(C_P2, Alive and (not W0.HasExited));
end;

/// <summary>X1 / X2: a viewer this run did not start is neither adopted nor stopped, whatever its image name.</summary>
procedure OutsideChecks(pRec: TC4Rec; pVh: TVh; pOther: TT4e10Bg);
begin
  var H: THostProc:= THostProc.Create(pOther.Pid, pOther.Pid);  // its parent is this tester, not the "driver" named here
  try
    H.Kill('');
    var Mine: THostProc:= THostProc.Create(pOther.Pid, GetCurrentProcessId);  // positive control: the real parent is accepted
    try
      pRec.Add(C_X2, (not H.Valid) and Mine.Valid, 'foreign parent adopted=' + H.Valid.ToString + ' real parent adopted=' + Mine.Valid.ToString);
    finally
      Mine.Free;
    end;
  finally
    H.Free;
  end;
  pVh.KillAll;
  Sleep(SETTLE_MS);
  pRec.Add(C_X1, not pOther.HasExited, 'outside viewer pid=' + pOther.Pid.ToString + ' exited=' + pOther.HasExited.ToString);
end;

procedure TDLT4e10V160ViewhostTest.RunChecks;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e10Fx:= TT4e10Fx.Create('t4e10vhost');
  var Vh: TVh:= TVh.Create;
  var Mine: TArray<string>:= Ids;
  var Lad: string:= GetEnvironmentVariable(LAD_ENV);
  Vh.Work:= Fx.P('vh');
  try
    try
      TDirectory.CreateDirectory(Vh.Work);
      var Host: string:= GetEnvironmentVariable(HOST_ENV);
      if Host = '' then
      begin
        Host:= TDLPaths.Repo(HOST_REL);
        if (not TFile.Exists(Host)) and TT4eDcc.Available then
          TT4eDcc.MsBuild(TDLPaths.Repo(HOST_DPROJ), 'Debug', 'Win64');
      end;
      var Loader: string:= GetEnvironmentVariable('DRAGLINT_WEBVIEW2_LOADER');
      if Loader = '' then
        Loader:= TDLPaths.Repo(LOADER_REL);
      for var Need: string in [Host, Loader] do
        if not TFile.Exists(Need) then
          raise ET4e10.Create('FATAL: not found: ' + Need);
      var Drv: string:= TPath.Combine(Vh.Work, 'drv');
      TDirectory.CreateDirectory(TPath.Combine(Drv, 'dcu'));
      var Bl: string:= TPath.Combine(Drv, 'build.log');
      var B: TDLProcResult:= TT4e10.GatedBat(Drv, 'b.bat', ['cd /d "' + TDLPaths.Repo('tests\autotest\view-host-driver') + '"',
        'dcc64 -B -Q -E"' + Drv + '" -NU"' + TPath.Combine(Drv, 'dcu') + '" -NSSystem;Winapi;Vcl ViewHostParent.dpr']);
      var Built: Boolean:= C4Rx(B.StdOut, 'BUILD_EXITCODE=0');
      FRec.Add(C_BUILD, Built, TT4e10.Tail(B.StdOut, 3) + Bl);  // dl:ok magic-literal@afa9 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      if not Built then
      begin
        TT4e10.NotReached(FRec, Mine, FRec.Count, 'driver build failed');
        Exit;
      end;
      Vh.Parent:= TPath.Combine(Drv, 'ViewHostParent.exe');
      var H1: string:= TPath.Combine(Vh.Work, 'host');
      var H2: string:= TPath.Combine(Vh.Work, 'host-noloader');
      TDirectory.CreateDirectory(H1);
      TDirectory.CreateDirectory(H2);
      TFile.Copy(Host, TPath.Combine(H1, VIEW_EXE), True);
      TFile.Copy(Host, TPath.Combine(H2, VIEW_EXE), True);
      TFile.Copy(Loader, TPath.Combine(H1, 'WebView2Loader.dll'), True);
      Vh.HostA:= TPath.Combine(H1, VIEW_EXE);
      var A: string:= TPath.Combine(Vh.Work, 'a.html');
      var PageA: string:= '<!doctype html><html><head><meta charset="utf-8"><title>A</title></head><body style="margin:0">' +
        '<a id="row" href="draglint://open?file=C%3A%5Cx%5CU.pas&amp;line=42">row U.pas:42</a><script>' + BRIDGE +
        'if(host){host.addEventListener(''message'',function(e){' +
        'if(e.data.kind===''click''){document.getElementById(''row'').click();return;}' +
        'if(e.data.kind===''open''){host.postMessage({v:1,kind:''open'',file:''U.pas'',line:42});return;}' +
        'host.postMessage({v:1,kind:''echo'',data:e.data});});' +
        'host.postMessage({v:1,kind:''ready'',bundle:''page-A'',w:window.innerWidth,h:window.innerHeight});}</script></body></html>';
      var PageB: string:= '<!doctype html><html><head><meta charset="utf-8"><title>B</title></head><body><p>B</p><script>' + BRIDGE +
        'if(host){host.postMessage({v:1,kind:''ready'',bundle:''page-B''});}</script></body></html>';
      TFile.WriteAllText(A, PageA, TEncoding.UTF8);
      var Bdir: string:= TPath.Combine(Vh.Work, 'bundle b');
      TDirectory.CreateDirectory(Bdir);
      TFile.WriteAllText(TPath.Combine(Bdir, 'index.html'), PageB, TEncoding.UTF8);
      TDirectory.CreateDirectory(Fx.P('lad'));
      TT4e10.SetEnv(LAD_ENV, Fx.P('lad'));
      // Somebody else's viewer: same image name, own folder, not registered with Vh.
      var Outside: string:= TPath.Combine(Vh.Work, 'outside');
      TDirectory.CreateDirectory(Outside);
      TFile.Copy(Host, TPath.Combine(Outside, VIEW_EXE), True);
      TFile.Copy(Loader, TPath.Combine(Outside, 'WebView2Loader.dll'), True);
      var Other: TT4e10Bg:= Vh.Start(TPath.Combine(Outside, VIEW_EXE), ['--bundle', A], 'outside');
      try
        UsageChecks(FRec, Vh, A, TPath.Combine(H2, VIEW_EXE), Vh.Work);
        HostModeChecks(FRec, Vh, A, Bdir, Vh.Work);
        ParentChecks(FRec, Vh, A);
        WatchChecks(FRec, Vh, A);
        OutsideChecks(FRec, Vh, Other);
      finally
        Other.Free;
      end;
    except
      on Ex: Exception do
        TT4e10.NotReached(FRec, Mine, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    TT4e10.SetEnv(LAD_ENV, Lad);
    Vh.KillAll;
    TDLTemp.DeleteTree(Fx.P('lad'), UDF_DELETE_TRIES);  // the browser processes leave by themselves a moment after the last host
    Sleep(SETTLE_MS div 5);  // dl:ok magic-literal@f492 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    Vh.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e10V160ViewhostTest.SetupFixture;
begin
  var Why: string;
  if TDLGuiStop.ShortOfAtoms(Why) then
  begin
    FRec:= TC4Rec.Create;
    for var Id: string in Ids do
      FRec.Add(Id, True, Why);
    Exit;
  end;
  { the viewer has seconds to start and to end, and its browser needs the processor for both }
  TDLGuiApp.OnPrivateDesktop(
    procedure
    begin
      TDLProcess.AtNormalPriority(procedure begin RunChecks; end);
    end);
end;

procedure TDLT4e10V160ViewhostTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e10V160ViewhostTest.TT4e10ViewhostCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e10ViewhostCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e10V160ViewhostTest);

end.
