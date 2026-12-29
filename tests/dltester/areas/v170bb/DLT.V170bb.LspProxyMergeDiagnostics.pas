unit DLT.V170bb.LspProxyMergeDiagnostics;

/// <summary>Twin of run_lsp_proxy_merge_diagnostics_guard.ps1: `lsp --proxy --merge-diagnostics` appends drag-lint's findings to DelphiLSP's OWN
/// publishDiagnostics frame (merge plan A1; spec criteria 17, 18, 4, 19). Every byte-identity case is paired with a case where the SAME engine
/// does rewrite, so a proxy that never merges fails the guard. Cases (a) ON dirty: one frame with both sources; (b) clean: byte-identical;
/// (c) fail open on invalid JSON; (d) budget 0; (e) OFF = plain relay, ON differs; (f) a completion reply; (g) dirty buffer (didChange /
/// didSave) and (g2) didChange shapes the bounded head scan must not misread; (h) UTF-8 byte count; (i) default budget; (j) didClose / didOpen
/// clear the dirty flag; (k) a publish during the warm-up; (l) a slow lint delivered late; (m) the publish race; (n) a full merge queue never
/// drops a lint; (o) a file changed on disk is not left dirty; (p) a disk change re-lints a shown URI.</summary>
/// <remarks>All checks of the runner, one test per Check (the one name the runner uses twice is prefixed l:). The stub server
/// (tests\autotest\fixtures\lspproxy\LspStubServer.dpr) is built once per tester run by DLT.LspProxy; every child is a piped, drained, job-scoped
/// session. The runner's byte comparison is strict (no notice stripping), kept here. The runner carries dl:serial because the proxy family spawns
/// LspStub children; the twin tests a fixture-owned child and kills only its own job. About 2.5 minutes, mostly the runner's own waits.
/// Category v170bb.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_proxy_merge_diagnostics_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('v170bb')]
  TDLV170bbLspProxyMergeDiagnosticsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspProxyMergeDiagnosticsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.LspProxy,
  DLT.V170proxytwins.Common;

const
  ID_STUB = 'LspStubServer.exe built';
  ID_POS = 'positive control: the dirty fixture trips >= 1 lint finding';
  ID_CLEANCTRL = 'control: the clean fixture trips none';
  ID_A1 = 'exactly one publishDiagnostics frame';
  ID_A2 = 'it carries the stub diagnostic';
  ID_A3 = 'it carries a drag-lint diagnostic';
  ID_A4 = 'its Content-Length is exact';
  ID_E1 = 'plain relay = the pushed bytes verbatim';
  ID_E2 = 'OFF (budget flag only) = the plain relay, byte for byte';
  ID_E3 = 'ON differs from the plain relay (positive control)';
  ID_B1 = 'clean fixture: ON = plain relay';
  ID_C1 = 'invalid JSON: ON = plain relay';
  ID_C2 = 'exactly one stderr line names the merge';
  ID_D1 = 'budget 0, dirty fixture: the first publish is the original bytes';
  ID_F1 = 'completion reply: ON = plain relay';
  ID_F2 = 'the scripted item came back';
  ID_G1 = 'after didChange: the publish is the original bytes';
  ID_G2 = 'after didSave: the publish is merged (drag-lint present)';
  ID_I1 = 'run 1: the first publish is merged (drag-lint present)';
  ID_I2 = 'run 2: the first publish is merged (drag-lint present)';
  ID_J1 = 'after didChange + didClose: the publish is merged';
  ID_J2 = 'after didChange + didOpen: the publish is merged';
  ID_K1 = 'the publish arrived during the warm-up (forwarded unmerged)';
  ID_K2 = 'no "over its ... budget" line during the warm-up';
  ID_K3 = 'control: the publish came while the first lint ran (forwarded unmerged)';
  ID_K4 = 'no "over its ... budget" line while the first (cold) didOpen lint runs';
  ID_K5 = 'positive control: no warm-up, 1 ms budget -> the line IS written';
  ID_H1 = 'the frame was merged (drag-lint present)';
  ID_H2 = 'Content-Length = UTF-8 byte length of the body';
  ID_H3 = 'the stub message survives intact';
  ID_L1 = 'the first publish went out at once, unmerged (no drag-lint set known yet)';
  ID_L2 = 'a LATE publish for the URI carries both sources';
  ID_L3 = 'l: its Content-Length is exact';
  ID_L4 = 'the next (over-budget) forward carries the last known drag-lint set';
  ID_L5 = 'progress: window/workDoneProgress/create was sent';
  ID_L6 = 'progress: a begin naming the unit';
  ID_L7 = 'progress: an end';
  ID_L8 = 'progress: the client''s reply to create is consumed (never echoed back by DelphiLSP)';
  ID_L9 = 'control: no progress without the client capability (run a)';
  ID_M1 = 'the worker''s merged publish went out INSIDE the window, before the pump''s frame (the race happened)';
  ID_M2 = 'the LAST publish for the URI carries both sources';
  ID_N1 = 'control: the Dirty.pas publish was forwarded';
  ID_N2 = 'a publish for Dirty.pas carries drag-lint findings (the lint was not dropped)';
  ID_O1 = 'after a disk change: the publish is merged (drag-lint present)';
  ID_O2 = 'control: after a Deleted event the publish is still the original bytes';
  ID_P1 = 'control: the first publish carries drag-lint findings';
  ID_P2 = 'after the fix on disk: a later publish carries no drag-lint finding';
  SHAPE_PLAIN = 'plain layout (positive control: fast path taken)';
  SHAPE_FIRST = 'contentChanges first, uri beyond the 4 KB head';
  SHAPE_ESC = 'uri written with escaped slashes';
  SHAPE_INNER = 'an escaped \"uri\" inside the text comes first';
  SHAPE_NESTED = 'a NESTED "method":"didChange" in a non-didChange frame';
  DRAG = 'drag-lint';
  STUBSRC = 'delphilsp-stub';
  BUDGET_MS = '20000';
  TAG_FAST = 'test: didChange read from the head';
  METHOD_CHANGE = 'textDocument/didChange';
  METHOD_SAVE = 'textDocument/didSave';
  METHOD_OPEN = 'textDocument/didOpen';
  METHOD_CLOSE = 'textDocument/didClose';
  LINT_TIMEOUT_MS = 120000;
  UMLAUT = $00FC;
  HOVER_ID_BASE = 200;
  WATCH_CHANGED = 2;
  WATCH_DELETED = 3;
  GAP_DEFAULT_MS = 6000;
  GAP_SLOW_MS = 8000;
  GAP_MERGE_MS = 14000;
  GAP_QUEUE_MS = 15000;
  GAP_COLD_MS = 1000;
  BIG_TEXT_LEN = 6000;
  QUEUE_HOVERS = 10;
  INIT_JSON = '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"capabilities":{}}}';
  KEEP_JSON = '{"jsonrpc":"2.0","method":"$/setTrace","params":{"value":"off"}}';

type
  /// <summary>One parsed publishDiagnostics frame (the runner's Publishes item).</summary>
  TPub = record
    Frame: TDLProxyFrame;
    Sources: TArray<string>;
    Msgs: TArray<string>;
  end;

  /// <summary>The state one run of the runner script needs.</summary>
  TRun = class
  strict private
    FC: TPxCtx;
    FPushN: Integer;
    FDirtyUri: string;
  public
    /// <summary>Wraps the context.</summary>
    /// <param name="pC">The shared context (not owned).</param>
    /// <param name="pDirtyUri">The dirty fixture URI.</param>
    constructor Create(pC: TPxCtx; const pDirtyUri: string);
    /// <summary>The runner's Push: the pushed bytes are one publish frame, the child gets nothing else.</summary>
    /// <param name="pArgs">Proxy arguments.</param>
    /// <param name="pBody">The publish body.</param>
    /// <returns>The run.</returns>
    function Push(const pArgs: array of string; const pBody: string): TDLProxyRun;
    /// <summary>The context.</summary>
    property C: TPxCtx read FC;
    /// <summary>The dirty fixture URI.</summary>
    property DirtyUri: string read FDirtyUri;
  end;

constructor TRun.Create(pC: TPxCtx; const pDirtyUri: string);
begin
  inherited Create;
  FC:= pC;
  FDirtyUri:= pDirtyUri;
end;

function TRun.Push(const pArgs: array of string; const pBody: string): TDLProxyRun;
begin
  Inc(FPushN);
  var F: string:= FC.P('push' + IntToStr(FPushN) + '.bin');
  TFile.WriteAllBytes(F, TDLProxyWire.Frame(pBody));
  Result:= FC.Run(pArgs, ['DRAGLINT_STUB_PUBLISH_FILE=' + F], nil);
end;

/// <summary>The runner's Same: strict byte equality of two non-empty streams (no notice stripping).</summary>
function Same(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) > 0) and TDLProxyWire.BytesEqual(pA, pB);
end;

/// <summary>The runner's Publishes: every publishDiagnostics frame of the stream, in order.</summary>
function Publishes(const pOut: TBytes): TArray<TPub>;
begin
  Result:= nil;
  for var F: TDLProxyFrame in TDLProxyWire.Split(pOut) do
  begin
    var J: TJSONValue:= TJSONObject.ParseJSONValue(F.Body);
    try
      if TPxJ.Str(TPxJ.At(J, ['method'])) <> 'textDocument/publishDiagnostics' then
        Continue;
      var P: TPub:= Default(TPub);
      P.Frame:= F;
      var D: TJSONArray:= TPxJ.Arr(TPxJ.At(J, ['params', 'diagnostics']));
      if D <> nil then
        for var E: TJSONValue in D do
        begin
          P.Sources:= P.Sources + [TPxJ.Str(TPxJ.At(E, ['source']))];
          P.Msgs:= P.Msgs + [TPxJ.Str(TPxJ.At(E, ['message']))];
        end;
      Result:= Result + [P];
    finally
      J.Free;
    end;
  end;
end;

/// <summary>The publishes of pOut whose body contains pTag (the runner's `Where-Object { Body.Contains(tag) }`).</summary>
function WithTag(const pOut: TBytes; const pTag: string): TArray<TPub>;
begin
  Result:= nil;
  for var P: TPub in Publishes(pOut) do
    if P.Frame.Body.Contains(pTag) then
      Result:= Result + [P];
end;

/// <summary>True when pArr holds pItem.</summary>
function Has(const pArr: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pArr do
    if S = pItem then
      Exit(True);
end;

/// <summary>The sources of pP joined by ',' ('' for an empty list).</summary>
function Srcs(const pPubs: TArray<TPub>; pIndex: Integer): string;
begin
  Result:= if (pIndex >= 0) and (pIndex < Length(pPubs)) then string.Join(',', pPubs[pIndex].Sources) else '';
end;

/// <summary>True when the frame's declared length equals its present bytes and the UTF-8 byte count of its body.</summary>
function LengthExact(const pF: TDLProxyFrame): Boolean;
begin
  Result:= (pF.Declared = pF.Actual) and (pF.Declared = TEncoding.UTF8.GetByteCount(pF.Body));
end;

/// <summary>The runner's PublishBody: a stub publishDiagnostics notification with one delphilsp-stub error.</summary>
function PublishBody(const pUri, pMessage: string): string;
begin
  Result:= '{"jsonrpc":"2.0","method":"textDocument/publishDiagnostics","params":{"uri":"' + pUri +
    '","diagnostics":[{"range":{"start":{"line":0,"character":0},"end":{"line":0,"character":4}},"severity":1,"source":"' + STUBSRC +
    '","message":"' + pMessage + '"}]}}';
end;

/// <summary>The runner's DocNote: a document notification with an empty contentChanges.</summary>
function DocNote(const pMethod, pUri: string): TBytes;
begin
  Result:= TDLProxyWire.Frame('{"jsonrpc":"2.0","method":"' + pMethod + '","params":{"textDocument":{"uri":"' + pUri +
    '","version":2},"contentChanges":[]}}');
end;

/// <summary>The runner's Watched: workspace/didChangeWatchedFiles for one uri.</summary>
function Watched(const pUri: string; pType: Integer): TBytes;
begin
  Result:= TDLProxyWire.Frame('{"jsonrpc":"2.0","method":"workspace/didChangeWatchedFiles","params":{"changes":[{"uri":"' + pUri + '","type":' +
    IntToStr(pType) + '}]}}');
end;

/// <summary>Number of lint findings with a positive start_line in `lint pFile --json`.</summary>
function LintFindings(pC: TPxCtx; const pFile: string): Integer;
begin
  Result:= 0;
  var R: TDLProcResult:= TDLProcess.Run(pC.Exe, ['lint', pFile, '--json'], '', LINT_TIMEOUT_MS);
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    var A: TJSONArray:= TPxJ.Arr(J);
    if A <> nil then
      for var E: TJSONValue in A do
        if TPxJ.Int(TPxJ.At(E, ['start_line']), 0) > 0 then
          Inc(Result);
  finally
    J.Free;
  end;
end;

/// <summary>Cases (a) to (f) of the runner.</summary>
/// <param name="pR">The run state.</param>
/// <param name="pDirtyUri">The dirty fixture URI.</param>
/// <param name="pCleanUri">The clean fixture URI.</param>
/// <param name="pA">Out: the (a) ON run, kept for check L9.</param>
procedure CasesAtoF(pR: TRun; const pDirtyUri, pCleanUri: string; out pA: TDLProxyRun);
begin
  var C: TPxCtx:= pR.C;
  var Plain: TArray<string>:= ['lsp', '--proxy', '--delphi-lsp', C.Stub];
  var OffA: TArray<string>:= ['lsp', '--proxy', '--merge-budget-ms', BUDGET_MS, '--delphi-lsp', C.Stub];
  var OnA: TArray<string>:= ['lsp', '--proxy', '--merge-diagnostics', '--merge-budget-ms', BUDGET_MS, '--delphi-lsp', C.Stub];
  var ZeroA: TArray<string>:= ['lsp', '--proxy', '--merge-diagnostics', '--merge-budget-ms', '0', '--delphi-lsp', C.Stub];
  var DirtyBody: string:= PublishBody(pDirtyUri, 'stub-compiler-error-7f3a');
  // (a) ON, dirty
  pA:= pR.Push(OnA, DirtyBody);
  var APub: TArray<TPub>:= Publishes(pA.Out);
  C.Check(ID_A1, Length(APub) = 1, 'count=' + IntToStr(Length(APub)));
  C.Check(ID_A2, (Length(APub) = 1) and Has(APub[0].Sources, STUBSRC), 'sources=' + Srcs(APub, 0));
  C.Check(ID_A3, (Length(APub) = 1) and Has(APub[0].Sources, DRAG), 'sources=' + Srcs(APub, 0));
  C.Check(ID_A4, (Length(APub) = 1) and LengthExact(APub[0].Frame));
  // (e) OFF vs ON
  var EPlain: TDLProxyRun:= pR.Push(Plain, DirtyBody);
  var EOff: TDLProxyRun:= pR.Push(OffA, DirtyBody);
  var EWant: TBytes:= TDLProxyWire.Cat([TEncoding.ASCII.GetBytes('STUB-PREAMBLE-BEGIN'), TDLProxyWire.Frame(DirtyBody), TEncoding.ASCII.GetBytes('STUB-TRAILER-END')]);
  C.Check(ID_E1, Same(EPlain.Out, EWant), Format('plain=%d want=%d', [Length(EPlain.Out), Length(EWant)]));
  C.Check(ID_E2, Same(EOff.Out, EPlain.Out), Format('off=%d plain=%d', [Length(EOff.Out), Length(EPlain.Out)]));
  C.Check(ID_E3, not Same(pA.Out, EPlain.Out), Format('on=%d plain=%d', [Length(pA.Out), Length(EPlain.Out)]));
  // (b) ON, clean
  var CleanBody: string:= PublishBody(pCleanUri, 'stub-compiler-error-7f3a');
  var BOn: TDLProxyRun:= pR.Push(OnA, CleanBody);
  var BPlain: TDLProxyRun:= pR.Push(Plain, CleanBody);
  C.Check(ID_B1, Same(BOn.Out, BPlain.Out), Format('on=%d plain=%d', [Length(BOn.Out), Length(BPlain.Out)]));
  // (c) FAIL OPEN on invalid JSON
  var BadBody: string:= '{"jsonrpc":"2.0","method":"textDocument/publishDiagnostics","params":{"uri":"' + pDirtyUri + '", BROKEN';
  var COn: TDLProxyRun:= pR.Push(OnA, BadBody);
  var CPlain: TDLProxyRun:= pR.Push(Plain, BadBody);
  C.Check(ID_C1, Same(COn.Out, CPlain.Out), Format('on=%d plain=%d', [Length(COn.Out), Length(CPlain.Out)]));
  var CLines: Integer:= 0;
  for var L: string in COn.ErrText.Split([#13#10, #10]) do
    if TRegEx.IsMatch(L, 'merge', [roIgnoreCase]) then
      Inc(CLines);
  C.Check(ID_C2, CLines = 1, Format('lines=%d err=%s', [CLines, COn.ErrText]));
  // (d) budget 0
  var DZero: TDLProxyRun:= pR.Push(ZeroA, DirtyBody);
  var DPub: TArray<TPub>:= Publishes(DZero.Out);
  C.Check(ID_D1, (Length(DPub) >= 1) and (DPub[0].Frame.Body = DirtyBody), 'count=' + IntToStr(Length(DPub)));
  // (f) scripted completion reply
  var Script: string:= C.P('script.tsv');
  TFile.WriteAllText(Script, 'textDocument/completion'#9'0'#9'{"isIncomplete":false,"items":[{"label":"StubItem"}]}'#13#10, TEncoding.ASCII);
  var FReq: TBytes:= TDLProxyWire.Frame('{"jsonrpc":"2.0","id":2,"method":"textDocument/completion","params":{"textDocument":{"uri":"' + pDirtyUri +
    '"},"position":{"line":0,"character":0}}}');
  var FOn: TDLProxyRun:= C.Run(OnA, ['DRAGLINT_STUB_SCRIPT=' + Script], FReq);
  var FOff: TDLProxyRun:= C.Run(Plain, ['DRAGLINT_STUB_SCRIPT=' + Script], FReq);
  C.Check(ID_F1, Same(FOn.Out, FOff.Out), Format('on=%d off=%d', [Length(FOn.Out), Length(FOff.Out)]));
  C.Check(ID_F2, FOn.OutText.Contains('StubItem'));
end;

/// <summary>Cases (g) and (g2): the dirty buffer and the didChange shapes.</summary>
/// <param name="pR">The run state.</param>
procedure CasesG(pR: TRun);
begin
  var C: TPxCtx:= pR.C;
  var OnA: TArray<string>:= ['lsp', '--proxy', '--merge-diagnostics', '--merge-budget-ms', BUDGET_MS, '--delphi-lsp', C.Stub];
  var Uri: string:= pR.DirtyUri;
  // (g) echo mode, two runs
  var Pub1: string:= PublishBody(Uri, 'stub-after-change-1111');
  var Pub2: string:= PublishBody(Uri, 'stub-after-save-2222');
  var G1In: TBytes:= TDLProxyWire.Cat([DocNote(METHOD_CHANGE, Uri), TDLProxyWire.Frame(Pub1)]);
  var G2In: TBytes:= TDLProxyWire.Cat([DocNote(METHOD_CHANGE, Uri), DocNote(METHOD_SAVE, Uri), TDLProxyWire.Frame(Pub2)]);
  var G1On: TDLProxyRun:= C.Run(OnA, [], G1In);
  var G2On: TDLProxyRun:= C.Run(OnA, [], G2In);
  var G1: TArray<TPub>:= WithTag(G1On.Out, 'stub-after-change-1111') + WithTag(G2On.Out, 'stub-after-change-1111');
  var G2: TArray<TPub>:= WithTag(G1On.Out, 'stub-after-save-2222') + WithTag(G2On.Out, 'stub-after-save-2222');
  C.Check(ID_G1, (Length(G1) = 1) and (G1[0].Frame.Body = Pub1), Format('count=%d sources=%s', [Length(G1), Srcs(G1, 0)]));
  C.Check(ID_G2, (Length(G2) = 1) and Has(G2[0].Sources, DRAG), Format('count=%d sources=%s', [Length(G2), Srcs(G2, 0)]));
  // (g2) shapes the bounded head scan must not misread
  var BigText: string:= '"' + StringOfChar('x', BIG_TEXT_LEN) + '"';
  var EscUri: string:= Uri.Replace('/', '\/');
  var Head: string:= '{"jsonrpc":"2.0","method":"textDocument/didChange","params":';
  var Names: TArray<string>:= [SHAPE_PLAIN, SHAPE_FIRST, SHAPE_ESC, SHAPE_INNER, SHAPE_NESTED];
  var Bodies: TArray<string>:= [
    Head + '{"textDocument":{"uri":"' + Uri + '","version":2},"contentChanges":[{"text":' + BigText + '}]}}',
    Head + '{"contentChanges":[{"text":' + BigText + '}],"textDocument":{"uri":"' + Uri + '","version":2}}}',
    Head + '{"textDocument":{"uri":"' + EscUri + '","version":2},"contentChanges":[{"text":"x"}]}}',
    Head + '{"contentChanges":[{"text":"a \"uri\":\"file:///C:/elsewhere/Other.pas\" b"}],"textDocument":{"uri":"' + Uri + '","version":2}}}',
    '{"jsonrpc":"2.0","params":{"textDocument":{"uri":"' + Uri + '"},"note":{"method":"textDocument/didChange"}},"method":"textDocument/didFrob"}'];
  var Dirty: TArray<Boolean>:= [True, True, True, True, False];
  var Path: TArray<string>:= ['fast', 'full', 'full', 'any', 'full'];
  for var N: Integer:= 0 to High(Names) do
  begin
    var Tag: string:= 'stub-g2-shape-' + IntToStr(N + 1);
    var R: TDLProxyRun:= C.Run(OnA, ['DRAGLINT_MERGE_TEST_FASTPATH=1'], TDLProxyWire.Cat([TDLProxyWire.Frame(Bodies[N]), TDLProxyWire.Frame(PublishBody(Uri, Tag))]));
    var PG: TArray<TPub>:= WithTag(R.Out, Tag);
    if Dirty[N] then
      C.Check(Names[N] + ': the publish after it is the original bytes (URI dirty)', (Length(PG) = 1) and (PG[0].Frame.Body = PublishBody(Uri, Tag)),
        Format('count=%d sources=%s', [Length(PG), Srcs(PG, 0)]))
    else
      C.Check(Names[N] + ': the publish after it is MERGED (URI not dirty)', (Length(PG) = 1) and Has(PG[0].Sources, DRAG),
        Format('count=%d sources=%s', [Length(PG), Srcs(PG, 0)]));
    var Fast: Boolean:= R.ErrText.Contains(TAG_FAST);
    if Path[N] = 'fast' then
      C.Check(Names[N] + ': the head scan took it (seam line on stderr)', Fast)
    else if Path[N] = 'full' then
      C.Check(Names[N] + ': the head scan declined it (no seam line)', not Fast);
  end;
end;

/// <summary>Cases (i) to (k) and (h): default budget, dirty flag clearing, warm-up.</summary>
/// <param name="pR">The run state.</param>
procedure CasesIJKH(pR: TRun);
begin
  var C: TPxCtx:= pR.C;
  var Uri: string:= pR.DirtyUri;
  var OnA: TArray<string>:= ['lsp', '--proxy', '--merge-diagnostics', '--merge-budget-ms', BUDGET_MS, '--delphi-lsp', C.Stub];
  var DefA: TArray<string>:= ['lsp', '--proxy', '--merge-diagnostics', '--delphi-lsp', C.Stub];
  // (i) default budget, twice
  var PubI: string:= PublishBody(Uri, 'stub-default-budget-3333');
  for var Run: Integer:= 1 to 2 do
  begin
    var IOn: TDLProxyRun:= C.Run(DefA, [], DocNote(METHOD_OPEN, Uri), TDLProxyWire.Frame(PubI), GAP_DEFAULT_MS);
    var IPub: TArray<TPub>:= WithTag(IOn.Out, 'stub-default-budget-3333');
    C.Check(Format('run %d: the first publish is merged (drag-lint present)', [Run]), (Length(IPub) = 1) and Has(IPub[0].Sources, DRAG),
      Format('count=%d sources=%s', [Length(IPub), Srcs(IPub, 0)]));
  end;
  // (j) didClose / didOpen clear the dirty flag
  var PubJ1: string:= PublishBody(Uri, 'stub-after-close-4444');
  var PubJ2: string:= PublishBody(Uri, 'stub-after-open-5555');
  var J1: TDLProxyRun:= C.Run(OnA, [], TDLProxyWire.Cat([DocNote(METHOD_CHANGE, Uri), DocNote(METHOD_CLOSE, Uri), TDLProxyWire.Frame(PubJ1)]));
  var J2: TDLProxyRun:= C.Run(OnA, [], TDLProxyWire.Cat([DocNote(METHOD_CHANGE, Uri), DocNote(METHOD_OPEN, Uri)]), TDLProxyWire.Frame(PubJ2), GAP_DEFAULT_MS);
  var JP1: TArray<TPub>:= WithTag(J1.Out, 'stub-after-close-4444');
  var JP2: TArray<TPub>:= WithTag(J2.Out, 'stub-after-open-5555');
  C.Check(ID_J1, (Length(JP1) = 1) and Has(JP1[0].Sources, DRAG), 'count=' + IntToStr(Length(JP1)));
  C.Check(ID_J2, (Length(JP2) = 1) and Has(JP2[0].Sources, DRAG), 'count=' + IntToStr(Length(JP2)));
  // (k) a publish DURING the warm-up is not an over-budget event
  var PubK: string:= PublishBody(Uri, 'stub-during-warmup-6666');
  var K1: TDLProxyRun:= C.Run(DefA, ['DRAGLINT_MERGE_TEST_LINT_DELAY_MS=3000'], TDLProxyWire.Cat([DocNote(METHOD_OPEN, Uri), TDLProxyWire.Frame(PubK)]));
  var KP: TArray<TPub>:= WithTag(K1.Out, 'stub-during-warmup-6666');
  C.Check(ID_K1, (Length(KP) >= 1) and not Has(KP[0].Sources, DRAG), Format('count=%d sources=%s', [Length(KP), Srcs(KP, 0)]));
  C.Check(ID_K2, not TRegEx.IsMatch(K1.ErrText, 'over its \d+ ms budget', [roIgnoreCase]), 'err=' + K1.ErrText);
  var PubK3: string:= PublishBody(Uri, 'stub-first-lint-cold-8888');
  var K3: TDLProxyRun:= C.Run(DefA, ['DRAGLINT_MERGE_TEST_LINT_DELAY_MS=3000'], DocNote(METHOD_OPEN, Uri), TDLProxyWire.Frame(PubK3), GAP_COLD_MS);
  var K3P: TArray<TPub>:= WithTag(K3.Out, 'stub-first-lint-cold-8888');
  C.Check(ID_K3, (Length(K3P) >= 1) and not Has(K3P[0].Sources, DRAG), Format('count=%d sources=%s', [Length(K3P), Srcs(K3P, 0)]));
  C.Check(ID_K4, not TRegEx.IsMatch(K3.ErrText, 'over its \d+ ms budget', [roIgnoreCase]), 'err=' + K3.ErrText);
  var K2: TDLProxyRun:= pR.Push(['lsp', '--proxy', '--merge-diagnostics', '--merge-budget-ms', '1', '--delphi-lsp', C.Stub], PublishBody(Uri, 'stub-no-warmup-7777'));
  C.Check(ID_K5, TRegEx.IsMatch(K2.ErrText, 'over its 1 ms budget', [roIgnoreCase]), 'err=' + K2.ErrText);
  // (h) non-ASCII message
  var UMsg: string:= 'stub-umlaut-' + Char(UMLAUT) + '-end';
  var HOn: TDLProxyRun:= pR.Push(OnA, PublishBody(Uri, UMsg));
  var HPub: TArray<TPub>:= Publishes(HOn.Out);
  var HOk: Boolean:= Length(HPub) = 1;
  C.Check(ID_H1, HOk and Has(HPub[0].Sources, DRAG), 'count=' + IntToStr(Length(HPub)));
  C.Check(ID_H2, HOk and LengthExact(HPub[0].Frame));
  var Intact: Integer:= 0;
  if HOk then
    for var M: string in HPub[0].Msgs do
      if M = UMsg then
        Inc(Intact);
  C.Check(ID_H3, HOk and (Intact = 1));
end;

/// <summary>Cases (l) to (n): a slow lint, the publish race, a full merge queue.</summary>
/// <param name="pR">The run state.</param>
/// <param name="pCleanUri">The clean fixture URI.</param>
/// <param name="pA">The (a) ON run.</param>
procedure CasesLMN(pR: TRun; const pCleanUri: string; const pA: TDLProxyRun);
begin
  var C: TPxCtx:= pR.C;
  var Uri: string:= pR.DirtyUri;
  var SlowA: TArray<string>:= ['lsp', '--proxy', '--merge-diagnostics', '--merge-budget-ms', '300', '--delphi-lsp', C.Stub];
  var InitP: TBytes:= TDLProxyWire.Frame('{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"capabilities":{"window":{"workDoneProgress":true}}}}');
  var ProgReply: TBytes:= TDLProxyWire.Frame('{"jsonrpc":"2.0","id":"drag-lint-progress-1","result":null}');
  var L: TDLProxyRun:= C.Run(SlowA, ['DRAGLINT_MERGE_TEST_LINT_DELAY_MS=1500'],
    TDLProxyWire.Cat([InitP, TDLProxyWire.Frame(PublishBody(Uri, 'stub-slow-lint-8888'))]),
    TDLProxyWire.Cat([ProgReply, TDLProxyWire.Frame(PublishBody(Uri, 'stub-second-publish-9999'))]), GAP_SLOW_MS);
  var LP1: TArray<TPub>:= WithTag(L.Out, 'stub-slow-lint-8888');
  var LP2: TArray<TPub>:= WithTag(L.Out, 'stub-second-publish-9999');
  C.Check(ID_L1, (Length(LP1) >= 1) and not Has(LP1[0].Sources, DRAG), Format('count=%d sources=%s', [Length(LP1), Srcs(LP1, 0)]));
  var LastSrc: TArray<string>:= if Length(LP1) >= 1 then LP1[High(LP1)].Sources else nil;
  C.Check(ID_L2, (Length(LP1) >= 2) and Has(LastSrc, STUBSRC) and Has(LastSrc, DRAG), Format('count=%d sources=%s', [Length(LP1), string.Join(',', LastSrc)]));
  C.Check(ID_L3, (Length(LP1) >= 2) and LengthExact(LP1[High(LP1)].Frame));
  C.Check(ID_L4, (Length(LP2) >= 1) and Has(LP2[0].Sources, STUBSRC) and Has(LP2[0].Sources, DRAG), Format('count=%d sources=%s', [Length(LP2), Srcs(LP2, 0)]));
  var LAll: string:= L.OutText;
  C.Check(ID_L5, LAll.Contains('"method":"window/workDoneProgress/create"'));
  C.Check(ID_L6, TRegEx.IsMatch(LAll, '"\$/progress".*"kind":"begin".*Dirty\.pas', [roIgnoreCase]));
  C.Check(ID_L7, TRegEx.IsMatch(LAll, '"\$/progress".*"kind":"end"', [roIgnoreCase]));
  C.Check(ID_L8, not LAll.Contains('"id":"drag-lint-progress-1","result"'));
  C.Check(ID_L9, not pA.OutText.Contains('$/progress'));
  // (m) the publish race
  var RaceA: TArray<string>:= ['lsp', '--proxy', '--merge-diagnostics', '--merge-budget-ms', '100', '--delphi-lsp', C.Stub];
  var Keep: TBytes:= TDLProxyWire.Frame(KEEP_JSON);
  var M: TDLProxyRun:= C.Run(RaceA, ['DRAGLINT_MERGE_TEST_LINT_DELAY_MS=500', 'DRAGLINT_MERGE_TEST_SC_WRITE_DELAY_MS=5000'],
    TDLProxyWire.Cat([TDLProxyWire.Frame(INIT_JSON), TDLProxyWire.Frame(PublishBody(Uri, 'stub-race-7777'))]), Keep, GAP_MERGE_MS);
  var MP: TArray<TPub>:= WithTag(M.Out, 'stub-race-7777');
  C.Check(ID_M1, (Length(MP) >= 2) and Has(MP[0].Sources, DRAG), 'count=' + IntToStr(Length(MP)));
  var MLast: TArray<string>:= if Length(MP) >= 1 then MP[High(MP)].Sources else nil;
  C.Check(ID_M2, (Length(MP) >= 1) and Has(MLast, STUBSRC) and Has(MLast, DRAG), Format('count=%d last=%s', [Length(MP), string.Join(',', MLast)]));
  // (n) a full merge queue never drops a lint
  var QA: TArray<string>:= ['lsp', '--proxy', '--merge-diagnostics', '--merge-hover', '--merge-budget-ms', '100', '--delphi-lsp', C.Stub];
  var NBytes: TBytes:= TDLProxyWire.Cat([TDLProxyWire.Frame(INIT_JSON), TDLProxyWire.Frame(PublishBody(pCleanUri, 'stub-busy-5555'))]);
  for var H: Integer:= 0 to QUEUE_HOVERS - 1 do
    NBytes:= TDLProxyWire.Cat([NBytes, TDLProxyWire.Frame('{"jsonrpc":"2.0","id":' + IntToStr(HOVER_ID_BASE + H) + ',"method":"textDocument/hover","params":{"textDocument":{"uri":"' +
      pCleanUri + '"},"position":{"line":' + IntToStr(H) + ',"character":1}}}')]);
  NBytes:= TDLProxyWire.Cat([NBytes, TDLProxyWire.Frame(PublishBody(Uri, 'stub-queue-full-6666'))]);
  var N: TDLProxyRun:= C.Run(QA, ['DRAGLINT_MERGE_TEST_LINT_DELAY_MS=1500'], NBytes, Keep, GAP_QUEUE_MS);
  var NP: TArray<TPub>:= WithTag(N.Out, 'stub-queue-full-6666');
  var WithDrag: Integer:= 0;
  for var P: TPub in NP do
    if Has(P.Sources, DRAG) then
      Inc(WithDrag);
  C.Check(ID_N1, Length(NP) >= 1, 'count=' + IntToStr(Length(NP)));
  C.Check(ID_N2, WithDrag >= 1, 'with drag-lint=' + IntToStr(WithDrag));
end;

/// <summary>Cases (o) and (p): a file changed on disk.</summary>
/// <param name="pR">The run state.</param>
/// <param name="pDirty">The dirty fixture path.</param>
procedure CasesOP(pR: TRun; const pDirty: string);
begin
  var C: TPxCtx:= pR.C;
  var Uri: string:= pR.DirtyUri;
  var OnA: TArray<string>:= ['lsp', '--proxy', '--merge-diagnostics', '--merge-budget-ms', BUDGET_MS, '--delphi-lsp', C.Stub];
  var PubO: string:= PublishBody(Uri, 'stub-after-reload-9999');
  var O1: TDLProxyRun:= C.Run(OnA, [], TDLProxyWire.Cat([DocNote(METHOD_CHANGE, Uri), Watched(Uri, WATCH_CHANGED), TDLProxyWire.Frame(PubO)]));
  var OP: TArray<TPub>:= WithTag(O1.Out, 'stub-after-reload-9999');
  C.Check(ID_O1, (Length(OP) = 1) and Has(OP[0].Sources, DRAG), Format('count=%d sources=%s', [Length(OP), Srcs(OP, 0)]));
  var O3: TDLProxyRun:= C.Run(OnA, [], TDLProxyWire.Cat([DocNote(METHOD_CHANGE, Uri), Watched(Uri, WATCH_DELETED), TDLProxyWire.Frame(PubO)]));
  var O3P: TArray<TPub>:= WithTag(O3.Out, 'stub-after-reload-9999');
  C.Check(ID_O2, (Length(O3P) = 1) and (O3P[0].Frame.Body = PubO), Format('count=%d sources=%s', [Length(O3P), Srcs(O3P, 0)]));
  // (p) a disk change re-lints a shown URI: the file is rewritten clean between the two writes
  var Fixed: string:= C.P('Fixed.pas');
  TFile.WriteAllText(Fixed, TFile.ReadAllText(pDirty, TEncoding.ASCII).Replace('unit Dirty;', 'unit Fixed;'), TEncoding.ASCII);
  var FixedUri: string:= TDLProxyWire.Uri(Fixed);
  var S: TDLProxySession:= TDLProxySession.Create(C.Exe, OnA, ExtractFilePath(Fixed), []);
  var PRun: TDLProxyRun;
  try
    S.Write(TDLProxyWire.Cat([TDLProxyWire.Frame(INIT_JSON), TDLProxyWire.Frame(PublishBody(FixedUri, 'stub-before-fix-8888'))]));
    Sleep(GAP_DEFAULT_MS);
    TFile.WriteAllText(Fixed, 'unit Fixed;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10, TEncoding.ASCII);
    S.Write(TDLProxyWire.Cat([DocNote(METHOD_CHANGE, FixedUri), Watched(FixedUri, WATCH_CHANGED)]));
    Sleep(GAP_DEFAULT_MS);
    PRun:= S.Finish(DLP_EXIT_MS);
  finally
    S.Free;
  end;
  var PP: TArray<TPub>:= WithTag(PRun.Out, 'stub-before-fix-8888');
  C.Check(ID_P1, (Length(PP) >= 1) and Has(PP[0].Sources, DRAG), 'count=' + IntToStr(Length(PP)));
  C.Check(ID_P2, (Length(PP) >= 2) and not Has(PP[High(PP)].Sources, DRAG), 'count=' + IntToStr(Length(PP)));
end;

procedure TDLV170bbLspProxyMergeDiagnosticsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var C: TPxCtx:= TPxCtx.Create('v170bbmd', FRec);
  try
    C.Check(ID_STUB, C.Stub <> '', C.Stub);
    if C.Stub = '' then
      Exit;
    var Dirty: string:= C.P('Dirty.pas');
    var Clean: string:= C.P('Clean.pas');
    TFile.WriteAllText(Dirty, 'unit Dirty;'#13#10#13#10'interface'#13#10#13#10'procedure Foo;'#13#10#13#10'implementation'#13#10#13#10'procedure Foo;'#13#10'begin'#13#10 +
      '  try'#13#10'    Foo;'#13#10'  except'#13#10'  end;'#13#10'end;'#13#10#13#10'end.'#13#10, TEncoding.ASCII);
    TFile.WriteAllText(Clean, 'unit Clean;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  CLEAN_VALUE = 1;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10, TEncoding.ASCII);
    TFile.WriteAllText(C.P('drag-lint-lint.json'), '{ "enabled": ["empty-except"] }', TEncoding.ASCII); { OFF by default since 2.9 }
    var DirtyN: Integer:= LintFindings(C, Dirty);
    var CleanN: Integer:= LintFindings(C, Clean);
    C.Check(ID_POS, DirtyN >= 1, 'findings=' + IntToStr(DirtyN));
    C.Check(ID_CLEANCTRL, CleanN = 0, 'findings=' + IntToStr(CleanN));
    var R: TRun:= TRun.Create(C, TDLProxyWire.Uri(Dirty));
    try
      var A: TDLProxyRun;
      CasesAtoF(R, R.DirtyUri, TDLProxyWire.Uri(Clean), A);
      CasesG(R);
      CasesIJKH(R);
      CasesLMN(R, TDLProxyWire.Uri(Clean), A);
      CasesOP(R, Dirty);
    finally
      R.Free;
    end;
  finally
    C.Free;
  end;
end;

procedure TDLV170bbLspProxyMergeDiagnosticsTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLV170bbLspProxyMergeDiagnosticsTest.T1LspProxyMergeDiagnosticsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspProxyMergeDiagnosticsCheck', [ID_STUB, ID_POS, ID_CLEANCTRL, ID_A1, ID_A2, ID_A3, ID_A4, ID_E1, ID_E2, ID_E3, ID_B1, ID_C1, ID_C2,
    ID_D1, ID_F1, ID_F2, ID_G1, ID_G2,
    SHAPE_PLAIN + ': the publish after it is the original bytes (URI dirty)', SHAPE_PLAIN + ': the head scan took it (seam line on stderr)',
    SHAPE_FIRST + ': the publish after it is the original bytes (URI dirty)', SHAPE_FIRST + ': the head scan declined it (no seam line)',
    SHAPE_ESC + ': the publish after it is the original bytes (URI dirty)', SHAPE_ESC + ': the head scan declined it (no seam line)',
    SHAPE_INNER + ': the publish after it is the original bytes (URI dirty)',
    SHAPE_NESTED + ': the publish after it is MERGED (URI not dirty)', SHAPE_NESTED + ': the head scan declined it (no seam line)',
    ID_I1, ID_I2, ID_J1, ID_J2, ID_K1, ID_K2, ID_K3, ID_K4, ID_K5, ID_H1, ID_H2, ID_H3,
    ID_L1, ID_L2, ID_L3, ID_L4, ID_L5, ID_L6, ID_L7, ID_L8, ID_L9, ID_M1, ID_M2, ID_N1, ID_N2, ID_O1, ID_O2, ID_P1, ID_P2]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLV170bbLspProxyMergeDiagnosticsTest);

end.
