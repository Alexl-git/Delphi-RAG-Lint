unit DLT.T4e10.V158ViewerDriver;

/// <summary>Twin of run_v158_viewer_driver.ps1: v158 VIEWER-DRIVER (G-77 S1/S2), the ask page in a REAL WebView2 host. tests\autotest\webview-driver\WebViewDriver.dpr (built gated with dcc64 into the scratch folder) plays the host; the twin asks a fixture chart, runs step files against the bundle and reads the driver's log: ready, ONE open message per row click (no draglint:// navigation), recentre by qualified name, the tab strip, resize re-fit, the bridge-off and cut-open controls, Fit width / wheel / Ctrl+wheel / Fit whole / wide-chart fallback.</summary>
/// <remarks>The runner's optional -BigDb block (D) is off in the battery and is not twinned. dot.exe (C:\Projects\GraphWiz) and the x64 WebView2Loader.dll (env DRAGLINT_WEBVIEW2_LOADER, else the Windows Kits path, else the tree's third_party\webview2\x64) are required: missing -> the runner exits 2 (FATAL), the twin fails every check. The WebView2 processes are stopped and the work folder is deleted with a bounded retry; check Z fails when a leak remains. 29 checks -> 29 tests. Category t4e10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v158_viewer_driver.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e10')]
  TDLT4e10V158ViewerDriverTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e10ViewerDriverCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.RegularExpressions,
  System.Generics.Collections,
  DLB.Checks,
  DLB.TestXml,
  DLT.OwnStation,
  DLT.Process,
  DLT.Paths,
  DLT.T4e10.Common;

const
  DOT_EXE = 'C:\Projects\GraphWiz\Graphviz-16.1.0-win64\bin\dot.exe';  // dl:ok hardcoded-absolute-path@f6d0 -- REVIEWED 2026-12-08 DTEST4E-LINT: fixture text or tool location that mirrors the runner; guarded by an existence check, never written
  LOADER_DEFAULT = 'C:\Program Files (x86)\Windows Kits\10\Windows Performance Toolkit\WebView2Loader.dll';  // dl:ok hardcoded-absolute-path@a012 -- REVIEWED 2026-12-08 DTEST4E-LINT: fixture text or tool location that mirrors the runner; guarded by an existence check, never written
  /// <summary>The tree's x64 loader, used when LOADER_DEFAULT is not installed (a machine without the Performance Toolkit).</summary>
  LOADER_REPO = 'third_party\webview2\x64\WebView2Loader.dll';
  DRIVER_TIMEOUT_MS = 60000;
  DRIVER_SLACK_MS = 30000;
  CLEAN_TRIES = 120;
  CLEAN_WAIT_MS = 500;
  CLEAN_KILL_EVERY = 10;  // one sweep per 5 s, 60 s in all (INT-2 1.70: 30 s left the udf folder behind on a loaded machine)
  EPS = 0.001;
  PX_SLACK = 2;
  FLOOR_PX = 11.9;
  C_BUILD = 'driver builds (dcc64)';
  C_ASK = 'ask who-writes exits 0';
  C_META = 'meta.json nodes[] present';
  C_A_QUIT = 'A: driver ran to quit';
  C_A_READY = 'A: ready arrives (v1)';
  C_A_OPEN = 'A: a row click is exactly one open message with that row''s file + line';
  C_A_NAV = 'A: and no draglint:// navigation reached the host';
  C_A_RC = 'A: recentre posts the row''s qualified name and question from nodes[]';
  C_A_PROBES = 'A: three probes answered';
  C_A_TABS = 'A: host tab list draws two tabs';
  C_A_LINKS = 'A: nodes[] count equals the page''s draglint link count';
  C_A_R1 = 'A: resize 1 re-fits the chart inside the view';
  C_A_S1 = 'A: resize 1 leaves no page scrollbar';
  C_A_R2 = 'A: resize 2 re-fits the chart inside the view';
  C_A_S2 = 'A: resize 2 leaves no page scrollbar';
  C_A_DIFF = 'A: the two sizes give two different views';
  C_A_TAB = 'A: tab click posts tab b';
  C_A_CLOSE = 'A: close click posts close b';
  C_B = 'B: bridge off -- no message, the click reaches the host as draglint://';
  C_C = 'C: POSITIVE CONTROL -- the open check fails on a page whose open post is cut';
  C_E_PROBES = 'E: five probes answered';
  C_E_FIT = 'E: opens in Fit width, labels at or above the floor';
  C_E_TALL = 'E: a tall chart grows DOWN: vertical scroll in the view, none sideways, none on the page';
  C_E_WHEEL = 'E: the wheel scrolls down and does not zoom';
  C_E_CTRL = 'E: Ctrl+wheel zooms';
  C_E_WHOLE = 'E: Fit whole shows the whole chart, nothing to scroll';
  C_E_AGAIN = 'E: Fit width again';
  C_F = 'F: a chart wider than the view at the floor stops AT the floor and scrolls sideways (fallback)';
  C_Z = 'Z: the work folder is gone after the run (no TEMP leak)';

function Ids: TArray<string>;
begin
  Result:= [C_BUILD, C_ASK, C_META, C_A_QUIT, C_A_READY, C_A_OPEN, C_A_NAV, C_A_RC, C_A_PROBES, C_A_TABS, C_A_LINKS, C_A_R1, C_A_S1,
    C_A_R2, C_A_S2, C_A_DIFF, C_A_TAB, C_A_CLOSE, C_B, C_C, C_E_PROBES, C_E_FIT, C_E_TALL, C_E_WHEEL, C_E_CTRL, C_E_WHOLE, C_E_AGAIN,
    C_F, C_Z];
end;

type
  /// <summary>One driver run: exit code and the log rows (ms, kind, text).</summary>
  TRun = record
    Exit: Integer;
    Kinds: TArray<string>;
    Texts: TArray<string>;
  end;

  /// <summary>Per-run state of the twin: work folder, driver, owned JSON.</summary>
  TVd = class
  strict private
    FDocs: TObjectList<TJSONValue>;
  public
    Work, Driver: string;
    constructor Create;
    destructor Destroy; override;
    function Drive(const pName: string; const pSteps: TArray<string>): TRun;
    function Msgs(const pRun: TRun; const pKind: string): TArray<TJSONValue>;
  end;

constructor TVd.Create;
begin
  inherited Create;
  FDocs:= TObjectList<TJSONValue>.Create(True);
end;

destructor TVd.Destroy;
begin
  FDocs.Free;
  inherited Destroy;
end;

function TVd.Drive(const pName: string; const pSteps: TArray<string>): TRun;
begin
  var Sf: string:= TPath.Combine(Work, pName + '.steps.txt');
  var Lf: string:= TPath.Combine(Work, pName + '.log.txt');
  TFile.WriteAllText(Sf, string.Join(#13#10, pSteps), TEncoding.ASCII);
  var D: TDLProcResult:= TDLProcess.Run(Driver, [Sf, Lf, TPath.Combine(Work, 'udf-' + pName), DRIVER_TIMEOUT_MS.ToString], Work,
    DRIVER_TIMEOUT_MS + DRIVER_SLACK_MS);
  Result.Exit:= D.ExitCode;
  Result.Kinds:= nil;
  Result.Texts:= nil;
  if TFile.Exists(Lf) then
    for var L: string in TFile.ReadAllLines(Lf) do
    begin
      var T1: Integer:= L.IndexOf(#9);
      var T2: Integer:= (if T1 >= 0 then L.IndexOf(#9, T1 + 1) else -1);
      if T2 < 0 then
        Continue;
      Result.Kinds:= Result.Kinds + [L.Substring(T1 + 1, T2 - T1 - 1)];
      Result.Texts:= Result.Texts + [L.Substring(T2 + 1)];
    end;
end;

function TVd.Msgs(const pRun: TRun; const pKind: string): TArray<TJSONValue>;
begin
  Result:= nil;
  for var I: Integer:= 0 to High(pRun.Kinds) do
    if pRun.Kinds[I] = 'MSG' then
    begin
      var J: TJSONValue:= TJSONObject.ParseJSONValue(pRun.Texts[I]);
      if J = nil then
        Continue;
      FDocs.Add(J);
      if SameText(TT4e10.JsonStr(J, 'kind'), pKind) then
        Result:= Result + [J];
    end;
end;

function Url(const pPath: string): string;
begin
  Result:= 'file:///' + pPath.Replace('\', '/').Replace(' ', '%20');
end;

function Js(const pText: string): string;
begin
  Result:= 'js ' + pText.Replace('`', '''');
end;

function MakeVariant(const pName, pHtml, pDir, pFrom, pTo: string): string;
begin
  if not pHtml.Contains(pFrom) then
    raise ET4e10.Create('variant ' + pName + ': marker not found: ' + pFrom);
  Result:= TPath.Combine(pDir, pName + '.html');
  TFile.WriteAllText(Result, pHtml.Replace(pFrom, pTo), TEncoding.UTF8);
end;

function CountKind(const pRun: TRun; const pKind: string): Integer;
begin
  Result:= 0;
  for var K: string in pRun.Kinds do
    if K = pKind then
      Inc(Result);
end;

function FirstText(const pRun: TRun; const pKind: string): string;
begin
  Result:= '';
  for var I: Integer:= 0 to High(pRun.Kinds) do
    if pRun.Kinds[I] = pKind then
      Exit(pRun.Texts[I]);
end;

function Fits(pS: TJSONValue): Boolean;
begin
  Result:= False;
  if pS = nil then
    Exit;
  var Fit1: Boolean:= TT4e10.JsonBool(pS, 'atFit') and ((TT4e10.JsonNum(pS, 'bw') * TT4e10.JsonNum(pS, 'k')) <= (TT4e10.JsonNum(pS, 'w') + 1)) and
    ((Abs(TT4e10.JsonNum(pS, 'bw') * TT4e10.JsonNum(pS, 'k') - TT4e10.JsonNum(pS, 'w')) < PX_SLACK) or (Abs(TT4e10.JsonNum(pS, 'bh') * TT4e10.JsonNum(pS, 'k') - TT4e10.JsonNum(pS, 'h')) < PX_SLACK) or
    (TT4e10.JsonNum(pS, 'k') = 1));  // dl:ok float-equality-comparison@2185 -- REVIEWED 2026-12-08 DTEST4E-LINT: test assertion compares exact values the runner also compares exactly
  Result:= Fit1 or (TT4e10.JsonBool(pS, 'atFit') and (Abs(TT4e10.JsonNum(pS, 'k') - TT4e10.JsonNum(pS, 'kFloor')) < EPS));
end;

procedure ProbeChecks(pRec: TC4Rec; pVd: TVd; const pA: TRun);
begin
  var Pr: TArray<TJSONValue>:= pVd.Msgs(pA, 'probe');
  pRec.Add(C_A_PROBES, Length(Pr) = 3, 'probes=' + Length(Pr).ToString);  // dl:ok magic-literal@3fc8 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  if Length(Pr) <> 3 then  // dl:ok magic-literal@eaed -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    Exit;
  pRec.Add(C_A_TABS, (TT4e10.JsonNum(Pr[0], 'tabs') = 2) and TT4e10.JsonBool(Pr[0], 'tabsShown'), 'tabs=' + TT4e10.JsonStr(Pr[0], 'tabs'));  // dl:ok float-equality-comparison@1ee1 -- REVIEWED 2026-12-08 DTEST4E-LINT: test assertion compares exact values the runner also compares exactly
  var Ids2: TArray<string>:= [C_A_R1, C_A_S1, C_A_R2, C_A_S2];
  for var I: Integer:= 1 to 2 do
  begin
    pRec.Add(Ids2[(I - 1) * 2], Fits(Pr[I].FindValue('state')), TT4e10.OneLine(Pr[I].ToString));
    pRec.Add(Ids2[(I - 1) * 2 + 1], (not TT4e10.JsonBool(Pr[I], 'scrollX')) and (not TT4e10.JsonBool(Pr[I], 'scrollY')));
  end;
  pRec.Add(C_A_DIFF, TT4e10.JsonNum(Pr[1], 'state.w') <> TT4e10.JsonNum(Pr[2], 'state.w'));  // dl:ok float-equality-comparison@af42 -- REVIEWED 2026-12-08 DTEST4E-LINT: test assertion compares exact values the runner also compares exactly
end;

procedure TallChecks(pRec: TC4Rec; pVd: TVd; const pE: TRun);
begin
  var Ep: TArray<TJSONValue>:= pVd.Msgs(pE, 'probe');
  pRec.Add(C_E_PROBES, Length(Ep) = 5, 'probes=' + Length(Ep).ToString);  // dl:ok magic-literal@7d9e -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  if Length(Ep) <> 5 then  // dl:ok magic-literal@ee4e -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    Exit;
  var S0: TJSONValue:= Ep[0].FindValue('state');
  pRec.Add(C_E_FIT, (S0 <> nil) and (TT4e10.JsonStr(S0, 'mode') = 'width') and TT4e10.JsonBool(S0, 'atFit') and (TT4e10.JsonNum(S0, 'fontPx') > 0) and  // dl:ok boolean-expression-complexity@812e -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
    (TT4e10.JsonNum(S0, 'k') * TT4e10.JsonNum(S0, 'fontPx') >= FLOOR_PX) and ((Abs(TT4e10.JsonNum(S0, 'bw') * TT4e10.JsonNum(S0, 'k') - TT4e10.JsonNum(S0, 'w')) < PX_SLACK) or (TT4e10.JsonNum(S0, 'k') = 1)),  // dl:ok float-equality-comparison@94fe -- REVIEWED 2026-12-08 DTEST4E-LINT: test assertion compares exact values the runner also compares exactly
    TT4e10.OneLine(S0.ToString));
  pRec.Add(C_E_TALL, (S0 <> nil) and (TT4e10.JsonNum(S0, 'sh') > TT4e10.JsonNum(S0, 'ch') + 1) and (TT4e10.JsonNum(S0, 'sw') <= TT4e10.JsonNum(S0, 'cw') + 1) and
    (not TT4e10.JsonBool(Ep[0], 'scrollX')) and (not TT4e10.JsonBool(Ep[0], 'scrollY')), 'sw=' + TT4e10.JsonStr(S0, 'sw') + ' cw=' + TT4e10.JsonStr(S0, 'cw') + ' sh=' + TT4e10.JsonStr(S0, 'sh') +
    ' ch=' + TT4e10.JsonStr(S0, 'ch'));
  pRec.Add(C_E_WHEEL, (TT4e10.JsonNum(Ep[1], 'state.st') > TT4e10.JsonNum(S0, 'st')) and (TT4e10.JsonNum(Ep[1], 'state.k') = TT4e10.JsonNum(S0, 'k')),  // dl:ok float-equality-comparison@2fd6 -- REVIEWED 2026-12-08 DTEST4E-LINT: test assertion compares exact values the runner also compares exactly
    'st=' + TT4e10.JsonStr(S0, 'st') + '->' + TT4e10.JsonStr(Ep[1], 'state.st') + ' k=' + TT4e10.JsonStr(S0, 'k') + '->' + TT4e10.JsonStr(Ep[1], 'state.k'));
  pRec.Add(C_E_CTRL, TT4e10.JsonNum(Ep[2], 'state.k') > TT4e10.JsonNum(Ep[1], 'state.k'), 'k=' + TT4e10.JsonStr(Ep[1], 'state.k') + '->' + TT4e10.JsonStr(Ep[2], 'state.k'));
  var S3: TJSONValue:= Ep[3].FindValue('state');
  pRec.Add(C_E_WHOLE, (S3 <> nil) and (TT4e10.JsonStr(S3, 'mode') = 'whole') and TT4e10.JsonBool(S3, 'atFit') and (TT4e10.JsonNum(S3, 'bw') * TT4e10.JsonNum(S3, 'k') <= TT4e10.JsonNum(S3, 'w') + 1) and  // dl:ok boolean-expression-complexity@698e -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
    (TT4e10.JsonNum(S3, 'bh') * TT4e10.JsonNum(S3, 'k') <= TT4e10.JsonNum(S3, 'h') + 1) and (TT4e10.JsonNum(S3, 'sh') <= TT4e10.JsonNum(S3, 'ch') + 1), TT4e10.OneLine(S3.ToString));
  pRec.Add(C_E_AGAIN, (TT4e10.JsonStr(Ep[4], 'state.mode') = 'width') and (Abs(TT4e10.JsonNum(Ep[4], 'state.k') - TT4e10.JsonNum(S0, 'k')) < EPS));
end;

procedure RunScenarios(pRec: TC4Rec; pVd: TVd; const pPage, pHtml, pDir: string; pNodes: TJSONArray);
const
  CLICK_FIRST = 'js (function(){var a=document.querySelectorAll(`svg a`);for(var i=0;i<a.length;i++){var h=a[i].getAttribute(`xlink:href`)||a[i].getAttribute(`href`)||``;if(h.indexOf(`draglint://`)===0){a[i].dispatchEvent(new MouseEvent(`click`,{bubbles:true,cancelable:true,view:window}));return;}}})()';
  HOVER_RECENTRE = 'js (function(){var a=document.querySelectorAll(`svg a`);for(var i=0;i<a.length;i++){var h=a[i].getAttribute(`xlink:href`)||``;if(h.indexOf(`draglint://`)===0){a[i].dispatchEvent(new MouseEvent(`mouseover`,{bubbles:true}));break;}}document.querySelector(`[data-zoom=recentre]`).click();})()';
  PROBE = 'js (function(){var v=window.dlViewer&&window.dlViewer.state?window.dlViewer.state():null;var d=document.documentElement;window.chrome.webview.postMessage({kind:`probe`,state:v,tabs:document.querySelectorAll(`#dl-tabs [data-tab]`).length,tabsShown:!document.getElementById(`dl-tabs`)||!document.getElementById(`dl-tabs`).hidden,scrollX:d.scrollWidth>d.clientWidth,scrollY:d.scrollHeight>d.clientHeight,links:document.querySelectorAll(`svg a[*|href^=\`draglint://\`]`).length});})()';
  TABS = 'post {"v":1,"kind":"tabs","active":"a","tabs":[{"id":"a","title":"who-writes FName"},{"id":"b","title":"butterfly Load"}]}';
  CLICK_TAB_B = 'js document.querySelector(`#dl-tabs [data-tab=b] .tabt`).click()';
  CLOSE_TAB_B = 'js document.querySelector(`#dl-tabs [data-close=b]`).click()';
  WHEEL = 'js (function(){var v=document.querySelector(`.zview`);v.dispatchEvent(new WheelEvent(`wheel`,{deltaY:400,bubbles:true,cancelable:true,clientX:50,clientY:50}));})()';
  CTRL_WHEEL = 'js (function(){var v=document.querySelector(`.zview`);var r=v.getBoundingClientRect();v.dispatchEvent(new WheelEvent(`wheel`,{deltaY:-100,ctrlKey:true,bubbles:true,cancelable:true,clientX:r.left+40,clientY:r.top+40}));})()';
  WHOLE = 'js document.querySelector(`[data-zoom=whole]`).click()';
  FIT_W = 'js document.querySelector(`[data-zoom=fit]`).click()';
begin
  var NoBridge: string:= MakeVariant('nobridge', pHtml, pDir, 'var host = window.chrome && window.chrome.webview;', 'var host = null;');
  var CutOpen: string:= MakeVariant('cutopen', pHtml, pDir, 'post({ kind: ''open''', 'void ({ kind: ''open''');
  var Node0: TJSONValue:= pNodes.Items[0];
  var Cl: string:= Js(CLICK_FIRST.Substring(3));  // dl:ok magic-literal@edc3 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  var Pr: string:= Js(PROBE.Substring(3));  // dl:ok magic-literal@a565 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  var A: TRun:= pVd.Drive('A', ['nav ' + Url(pPage), 'wait 400', Cl, 'wait 300', Js(HOVER_RECENTRE.Substring(3)), 'wait 300', TABS, 'wait 200', Pr,  // dl:ok magic-literal@eed3 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    'wait 200', Js(CLICK_TAB_B.Substring(3)), 'wait 150', Js(CLOSE_TAB_B.Substring(3)), 'wait 150', 'size 1400 700', 'wait 400', Pr, 'wait 200',  // dl:ok magic-literal@15ef -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    'size 600 900', 'wait 400', Pr, 'wait 300', 'quit']);
  pRec.Add(C_A_QUIT, A.Exit = 0, 'exit=' + A.Exit.ToString);
  var Ready: Integer:= 0;
  for var M: TJSONValue in pVd.Msgs(A, 'ready') do
    if TT4e10.JsonNum(M, 'v') = 1 then  // dl:ok float-equality-comparison@b0ce -- REVIEWED 2026-12-08 DTEST4E-LINT: test assertion compares exact values the runner also compares exactly
      Inc(Ready);
  pRec.Add(C_A_READY, Ready = 1);
  var Open: TArray<TJSONValue>:= pVd.Msgs(A, 'open');
  pRec.Add(C_A_OPEN, (Length(Open) = 1) and SameText(TT4e10.JsonStr(Open[0], 'file'), TT4e10.JsonStr(Node0, 'file')) and (TT4e10.JsonStr(Open[0], 'line') = TT4e10.JsonStr(Node0, 'line')),
    'open=' + Length(Open).ToString);
  pRec.Add(C_A_NAV, CountKind(A, 'INTERCEPT') = 0);
  var Rc: TArray<TJSONValue>:= pVd.Msgs(A, 'recentre');
  pRec.Add(C_A_RC, (Length(Rc) = 1) and SameText(TT4e10.JsonStr(Rc[0], 'target'), TT4e10.JsonStr(Node0, 'qname')) and TT4e10.JsonStr(Node0, 'qname').Contains('.') and
    SameText(TT4e10.JsonStr(Rc[0], 'question'), TT4e10.JsonStr(Node0, 'recentre.question')), 'recentre=' + Length(Rc).ToString);
  ProbeChecks(pRec, pVd, A);
  // links vs nodes needs probe 0
  var Pa: TArray<TJSONValue>:= pVd.Msgs(A, 'probe');
  if Length(Pa) = 3 then  // dl:ok magic-literal@fb09 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    pRec.Add(C_A_LINKS, TT4e10.JsonNum(Pa[0], 'links') = pNodes.Count, 'links=' + TT4e10.JsonStr(Pa[0], 'links') + ' nodes=' + pNodes.Count.ToString);  // dl:ok float-equality-comparison@a95e -- REVIEWED 2026-12-08 DTEST4E-LINT: test assertion compares exact values the runner also compares exactly
  var TabB: Integer:= 0;
  for var M: TJSONValue in pVd.Msgs(A, 'tab') do
    if SameText(TT4e10.JsonStr(M, 'id'), 'b') then
      Inc(TabB);
  pRec.Add(C_A_TAB, TabB = 1);
  var CloseB: Integer:= 0;
  for var M: TJSONValue in pVd.Msgs(A, 'close') do
    if SameText(TT4e10.JsonStr(M, 'id'), 'b') then
      Inc(CloseB);
  pRec.Add(C_A_CLOSE, CloseB = 1);
  // B: bridge off
  var B: TRun:= pVd.Drive('B', ['nav ' + Url(NoBridge), 'wait 400', Cl, 'wait 400', 'quit']);
  pRec.Add(C_B, (Length(pVd.Msgs(B, 'open')) = 0) and (CountKind(B, 'INTERCEPT') = 1) and C4Rx(FirstText(B, 'INTERCEPT'), 'line=' + TT4e10.JsonStr(Node0, 'line')),
    'intercepts=' + CountKind(B, 'INTERCEPT').ToString);
  // C: positive control
  var C: TRun:= pVd.Drive('C', ['nav ' + Url(CutOpen), 'wait 400', Cl, 'wait 400', 'quit']);
  var COk: Boolean:= Length(pVd.Msgs(C, 'open')) = 1;
  pRec.Add(C_C, not COk, 'open=' + Length(pVd.Msgs(C, 'open')).ToString + ' intercepts=' + CountKind(C, 'INTERCEPT').ToString);
end;

procedure WidthChecks(pRec: TC4Rec; pVd: TVd; const pHtml, pDir: string);
begin
  var Vb: TArray<string>:= nil;  // dl:ok write-only-local@2e31 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin line mirrors the runner; reviewed 1:1 against it
  var M: TMatch:= TRegEx.Match(pHtml, 'viewBox="([\d.]+) ([\d.]+) ([\d.]+) ([\d.]+)"');
  if not M.Success then
    raise ET4e10.Create('no viewBox in the ask page');
  var Vw: Double:= StrToFloat(M.Groups[3].Value, TFormatSettings.Invariant);
  var Vh: Double:= StrToFloat(M.Groups[4].Value, TFormatSettings.Invariant);
  var Fs: TFormatSettings:= TFormatSettings.Invariant;
  var Tall: string:= MakeVariant('tall', pHtml, pDir, M.Value, 'viewBox="0 0 ' + FloatToStr(Vw, Fs) + ' ' + FloatToStr(Vw * 6, Fs) + '"');  // dl:ok magic-literal@a385 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  var Wide: string:= MakeVariant('wide', pHtml, pDir, M.Value, 'viewBox="0 0 ' + FloatToStr(Vw * 8, Fs) + ' ' + FloatToStr(Vh, Fs) + '"');  // dl:ok magic-literal@1708 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  const PROBE = '(function(){var v=window.dlViewer&&window.dlViewer.state?window.dlViewer.state():null;var d=document.documentElement;window.chrome.webview.postMessage({kind:`probe`,state:v,tabs:document.querySelectorAll(`#dl-tabs [data-tab]`).length,tabsShown:!document.getElementById(`dl-tabs`)||!document.getElementById(`dl-tabs`).hidden,scrollX:d.scrollWidth>d.clientWidth,scrollY:d.scrollHeight>d.clientHeight,links:document.querySelectorAll(`svg a[*|href^=\`draglint://\`]`).length});})()';
  var Pr: string:= Js(PROBE);
  var Wheel: string:= Js('(function(){var v=document.querySelector(`.zview`);v.dispatchEvent(new WheelEvent(`wheel`,{deltaY:400,bubbles:true,cancelable:true,clientX:50,clientY:50}));})()');
  var Ctrl: string:= Js('(function(){var v=document.querySelector(`.zview`);var r=v.getBoundingClientRect();v.dispatchEvent(new WheelEvent(`wheel`,{deltaY:-100,ctrlKey:true,bubbles:true,cancelable:true,clientX:r.left+40,clientY:r.top+40}));})()');
  var Whole: string:= Js('document.querySelector(`[data-zoom=whole]`).click()');
  var FitW: string:= Js('document.querySelector(`[data-zoom=fit]`).click()');
  var E: TRun:= pVd.Drive('E', ['nav ' + Url(Tall), 'size 900 700', 'wait 500', Pr, 'wait 150', Wheel, 'wait 150', Pr, 'wait 150', Ctrl,
    'wait 150', Pr, 'wait 150', Whole, 'wait 200', Pr, 'wait 150', FitW, 'wait 200', Pr, 'wait 200', 'quit']);
  TallChecks(pRec, pVd, E);
  var F: TRun:= pVd.Drive('F', ['nav ' + Url(Wide), 'size 900 700', 'wait 500', Pr, 'wait 200', 'quit']);
  var Fp: TArray<TJSONValue>:= pVd.Msgs(F, 'probe');
  var Fs0: TJSONValue:= nil;
  if Length(Fp) = 1 then
    Fs0 := Fp[0].FindValue('state');
  pRec.Add(C_F, (Fs0 <> nil) and (TT4e10.JsonStr(Fs0, 'mode') = 'width') and (Abs(TT4e10.JsonNum(Fs0, 'k') - TT4e10.JsonNum(Fs0, 'kFloor')) < EPS) and
    (TT4e10.JsonNum(Fs0, 'sw') > TT4e10.JsonNum(Fs0, 'cw') + 1) and (not TT4e10.JsonBool(Fp[0], 'scrollX')), (if Fs0 <> nil then TT4e10.OneLine(Fs0.ToString) else 'no state'));
end;

procedure Cleanup(const pWork: string);
begin
  var S: string:= '$w = ''' + pWork + '''; Get-Process WebViewDriver -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$w*" } | ' +
    'Stop-Process -Force; Get-CimInstance Win32_Process -Filter "Name=''msedgewebview2.exe''" -ErrorAction SilentlyContinue | ' +
    'Where-Object { $_.CommandLine -and $_.CommandLine.IndexOf($w, [StringComparison]::OrdinalIgnoreCase) -ge 0 } | ForEach-Object { try { Stop-Process -Id $_.ProcessId -Force -ErrorAction Stop } catch { } }; "done"';
  for var Try_: Integer:= 1 to CLEAN_TRIES do
  begin
    if not TDirectory.Exists(pWork) then
      Break;
    if Try_ mod CLEAN_KILL_EVERY = 1 then
      TT4e10.Pwsh(S);  // again, not once: on a busy machine WebView2 starts a helper after the first sweep, and it holds its udf folder open
    try
      TDirectory.Delete(pWork, True);
    except  // dl:ok try-except-swallowed@4c7f -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin line mirrors the runner; reviewed 1:1 against it
      on EInOutError do
        Sleep(CLEAN_WAIT_MS);
      on EDirectoryNotFoundException do  // dl:ok except-handler-order@3dda -- REVIEWED 2026-12-08 DTEST4E-LINT: mirrors the runner handler order: both exceptions are handled the same way
        Break;
    end;
  end;
end;

{ The verdicts of the cases that ran in the second process; a case that is missing there stays unrecorded, and AssertCheck turns it red. }
procedure TakeOver(pRec: TC4Rec; const pCases: TArray<TDLBTestCase>);
begin
  for var C: TDLBTestCase in pCases do
    for var Id: string in Ids do
      if TDLBChecks.Key(C.Name).EndsWith('.' + Id) then
        pRec.Add(Id, C.Verdict <> tvFail, if C.Verdict = tvPass then '' else C.Text);
end;

procedure TDLT4e10V158ViewerDriverTest.SetupFixture;
var
  Why: string;
begin
  FRec:= TC4Rec.Create;
  { a WebView2 page follows a new window size on a desktop of the interactive station only, also on a hidden one }
  if TDLOwnStation.Lacks('a WebView2 page', Why) then
  begin
    TakeOver(FRec, TDLOwnStation.OnHiddenDesktop(QualifiedClassName));
    Exit;
  end;
  var Fx: TT4e10Fx:= TT4e10Fx.Create('t4e10vdrv');
  var Vd: TVd:= TVd.Create;
  var Mine: TArray<string>:= Ids;
  Vd.Work:= Fx.P('vd');
  try
    try
      var Loader: string:= GetEnvironmentVariable('DRAGLINT_WEBVIEW2_LOADER');
      { TEMPISO 1.70: the test machine has no Windows Performance Toolkit; the tree's own x64 loader (V160Viewhost's) stands in. }
      if Loader = '' then
        Loader:= if TFile.Exists(LOADER_DEFAULT) then LOADER_DEFAULT else TDLPaths.Repo(LOADER_REPO);
      for var Need: string in [TDLPaths.EngineExe, DOT_EXE, Loader] do
        if not TFile.Exists(Need) then
          raise ET4e10.Create('FATAL: not found: ' + Need);
      Fx.CopyFixture('tests\fixtures\compare-verb', 'vd');
      var Drv: string:= TPath.Combine(Vd.Work, 'drv');
      TDirectory.CreateDirectory(TPath.Combine(Drv, 'dcu'));
      var B: TDLProcResult:= TT4e10.GatedBat(Drv, 'b.bat', ['cd /d "' + TDLPaths.Repo('tests\autotest\webview-driver') + '"',
        'dcc64 -B -Q -E"' + Drv + '" -NU"' + TPath.Combine(Drv, 'dcu') + '" WebViewDriver.dpr']);
      var Built: Boolean:= C4Rx(B.StdOut, 'BUILD_EXITCODE=0');
      FRec.Add(C_BUILD, Built, TT4e10.Tail(B.StdOut, 3));  // dl:ok magic-literal@51ec -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      if not Built then
      begin
        TT4e10.NotReached(FRec, Mine, FRec.Count, 'driver build failed');
        Exit;
      end;
      TFile.Copy(Loader, TPath.Combine(Drv, 'WebView2Loader.dll'), True);
      Vd.Driver:= TPath.Combine(Drv, 'WebViewDriver.exe');
      var Proj: string:= TPath.Combine(Vd.Work, 'Cmp.dproj');
      var Db: string:= TPath.Combine(Vd.Work, 'cmp.sqlite');
      TT4e10.SetEnv('DRAGLINT_ASK_REPORT', TPath.Combine(Vd.Work, 'no-such-Ask-Report.ps1'));
      TT4e10.SetEnv('DRAGLINT_DOT', DOT_EXE);
      TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', Proj, '--db', Db], Vd.Work);
      var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['ask', 'who-writes', '--target', 'Unit1.TFoo.FName', '--project', Proj, '--db', Db,
        '--plain', '--out-root', TPath.Combine(Vd.Work, 'out')], Vd.Work);
      FRec.Add(C_ASK, R.ExitCode = 0, 'exit=' + R.ExitCode.ToString + ' err=' + TT4e10.OneLine(R.StdErr));
      var Pages: TArray<string>:= TDirectory.GetFiles(TPath.Combine(Vd.Work, 'out'), 'index.html', TSearchOption.soAllDirectories);
      var Page: string:= (if Length(Pages) > 0 then Pages[0] else '');
      if Page = '' then
        raise ET4e10.Create('no index.html under out');
      var Dir: string:= TPath.GetDirectoryName(Page);
      var Meta: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TPath.Combine(Dir, 'meta.json')));
      try
        var Nodes: TJSONArray:= nil;
        if (Meta <> nil) and (Meta.FindValue('nodes') is TJSONArray) then
          Nodes:= TJSONArray(Meta.FindValue('nodes'));
        FRec.Add(C_META, (Nodes <> nil) and (Nodes.Count > 0), 'nodes=' + (if Nodes <> nil then Nodes.Count.ToString else '0'));
        if (Nodes = nil) or (Nodes.Count = 0) then
          raise ET4e10.Create('no nodes in meta.json');
        var Html: string:= TFile.ReadAllText(Page, TEncoding.UTF8);
        RunScenarios(FRec, Vd, Page, Html, Dir, Nodes);
        WidthChecks(FRec, Vd, Html, Dir);
      finally
        Meta.Free;
      end;
    except
      on Ex: Exception do
        TT4e10.NotReached(FRec, Mine, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    TT4e10.SetEnv('DRAGLINT_ASK_REPORT', '');
    TT4e10.SetEnv('DRAGLINT_DOT', '');
    Cleanup(Vd.Work);
    FRec.Add(C_Z, not TDirectory.Exists(Vd.Work), Vd.Work);
    Vd.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e10V158ViewerDriverTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e10V158ViewerDriverTest.TT4e10ViewerDriverCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e10ViewerDriverCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e10V158ViewerDriverTest);

end.
