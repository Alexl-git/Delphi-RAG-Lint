unit DLT.V170proxytwins.StubModes;

/// <summary>Twin of run_lsp_proxy_stub_modes_guard.ps1: the stub server's PUSH, SCRIPTED and LOG modes and the proxy's acceptance of the
/// --merge-* flags (merge plan P0). (a) a pushed file reaches the client verbatim after the preamble (absent without the variable);
/// (b) scripted results come back framed with a correct Content-Length, a Content-Type-first request is answered, an unscripted one gets
/// -32601; (c) the request log names method and id; (d) the four shipped proxy guards pass with no stub variable set; (e) --merge-diagnostics
/// --merge-budget-ms 0 is accepted and relays the plain bytes, --merge-bogus is rejected with 3; (f) True + an EMPTY replacement forwards
/// the original frame.</summary>
/// <remarks>23 tests, 1:1 with the runner's Check lines. Section (d) runs the guard BODIES in-process, never pwsh: relay and trace
/// (DLT.V170proxytwins.Siblings), lifecycle (DLT.T4fs4.LspProxyLifecycleGuard.LifecycleGuard), byte identity (TS6Play.IdentityGuard); a
/// guard PASSES when it recorded at least one check and all of them passed. Category v170proxytwins.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_proxy_stub_modes_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('v170proxytwins')]
  TDLV170StubModesTest = class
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
    procedure T1StubModesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.LspProxy,
  DLT.T4fs6.ProxyPlay,
  DLT.T4fs4.LspProxyLifecycleGuard,
  DLT.V170proxytwins.Common,
  DLT.V170proxytwins.Siblings;

const
  ID_STUB = 'LspStubServer.exe built';
  ID_A1 = 'the pushed bytes follow the preamble verbatim';
  ID_A2 = 'positive control: no pushed bytes without the env var';
  ID_B1 = 'no preamble in scripted mode';
  ID_B2 = 'three responses (initialized is a notification: dropped)';
  ID_B3 = 'every response has a correct Content-Length';
  ID_B4 = 'initialize answered with the scripted result';
  ID_B5 = 'completion (Content-Type header FIRST) answered with the scripted result';
  ID_B6 = 'an unscripted request gets error -32601';
  ID_B7 = 'scripted mode exits 0 on stdin EOF';
  ID_C1 = 'the log lists initialize with its id';
  ID_C2 = 'the log lists completion with its id';
  ID_C3 = 'the log lists a notification with a dash';
  ID_E1 = 'exit code is the stub''s 42, not 3 (Unknown argument)';
  ID_E2 = 'the relay still delivers the preamble with merge on';
  ID_E3 = 'merge ON relays the same bytes as merge OFF (frames intercepted, all declined)';
  ID_E4 = 'positive control: --merge-bogus IS rejected with 3';
  ID_F1 = 'True + empty replacement relays the same bytes as merge OFF (no frame dropped)';
  ID_F2 = 'the echoed hover frame came back';
  ID_D_RELAY = 'run_lsp_proxy_relay_guard PASS';
  ID_D_LIFE = 'run_lsp_proxy_lifecycle_guard PASS';
  ID_D_IDENT = 'run_lsp_proxy_byte_identity_guard PASS';
  ID_D_TRACE = 'run_lsp_proxy_trace_guard PASS';
  STUB_TIMEOUT_MS = 20000;
  G_RELAY = 0;
  G_LIFE = 1;
  G_IDENT = 2;
  STUB_EXIT = 42;
  BAD_ARG_EXIT = 3;
  THREE = 3;
  PREVIEW = 60;
  INIT_RESULT = '{"capabilities":{"hoverProvider":true}}';
  COMP_RESULT = '{"isIncomplete":false,"items":[{"label":"StubItem"}]}';

type
  { Collects one guard body's checks into a single PASS verdict. }
  TGuardTally = class
  public
    Total: Integer;
    Failed: string;
    procedure Add(const pName: string; pOk: Boolean; const pDetail: string);
  end;

procedure TGuardTally.Add(const pName: string; pOk: Boolean; const pDetail: string);
begin
  Inc(Total);
  if not pOk then
    Failed:= Failed + '[FAIL] ' + pName + ' ' + pDetail + sLineBreak;
end;

procedure TDLV170StubModesTest.SetupFixture;
var
  Raw: TFunc<TArray<string>, TArray<string>, TBytes, TDLProxyRun>;
begin
  FRec:= TC4Rec.Create;
  var C: TPxCtx:= TPxCtx.Create('v170pxstub', FRec);
  try
    C.Check(ID_STUB, C.Stub <> '', C.Stub);
    if C.Stub = '' then
      Exit;
    Raw:= function(pArgs, pEnv: TArray<string>; pC1: TBytes): TDLProxyRun
      begin
        Result:= TDLProxyWire.Invoke(C.Exe, pArgs, C.P(''), pEnv, pC1, nil, 0, 0, STUB_TIMEOUT_MS);
      end;
    var ProxyArgs: TArray<string>:= ['lsp', '--proxy', '--delphi-lsp', C.Stub];
    // (a) PUSH MODE through the plain relay
    var PushBytes: TBytes:= TDLProxyWire.Frame('{"jsonrpc":"2.0","method":"textDocument/publishDiagnostics","params":{"uri":"file:///c:/x/Unit1.pas",' +
      '"diagnostics":[{"message":"stub-pushed-7f3a"}]}}');
    var PushFile: string:= C.P('push.bin');
    TFile.WriteAllBytes(PushFile, PushBytes);
    var Pushed: TDLProxyRun:= Raw(ProxyArgs, ['DRAGLINT_STUB_PUBLISH_FILE=' + PushFile], nil);
    var Got: string:= TDLProxyWire.Latin(Pushed.Out);
    C.Check(ID_A1, Got.StartsWith('STUB-PREAMBLE-BEGIN' + TDLProxyWire.Latin(PushBytes)), 'out=' + Got.Substring(0, PREVIEW));
    var PlainRun: TDLProxyRun:= Raw(ProxyArgs, [], nil);
    C.Check(ID_A2, not TRegEx.IsMatch(TDLProxyWire.Latin(PlainRun.Out), 'stub-pushed-7f3a', [roIgnoreCase]));
    // (b) SCRIPTED MODE + (c) LOG
    var Script: string:= C.P('script.tsv');
    var LogF: string:= C.P('requests.log');
    TDLProxyWire.WriteScript(Script, ['initialize'#9'0'#9 + INIT_RESULT, 'textDocument/completion'#9'0'#9 + COMP_RESULT]);
    var Req: TBytes:= TDLProxyWire.Cat([TDLProxyWire.Frame('{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'),
      TDLProxyWire.Frame('{"jsonrpc":"2.0","method":"initialized","params":{}}'),
      TDLProxyWire.Frame('{"jsonrpc":"2.0","id":2,"method":"textDocument/completion","params":{"textDocument":{"uri":"file:///c:/x/Unit1.pas"},' +
        '"position":{"line":0,"character":0}}}', 'Content-Type: application/vscode-jsonrpc; charset=utf-8'#13#10),
      TDLProxyWire.Frame('{"jsonrpc":"2.0","id":3,"method":"shutdown"}')]);
    var Sc: TDLProxyRun:= Raw(ProxyArgs, ['DRAGLINT_STUB_SCRIPT=' + Script, 'DRAGLINT_STUB_LOG=' + LogF], Req);
    var Frames: TArray<TDLProxyFrame>:= TDLProxyWire.Split(Sc.Out);
    C.Check(ID_B1, not TRegEx.IsMatch(TDLProxyWire.Latin(Sc.Out), 'STUB-PREAMBLE', [roIgnoreCase]));
    C.Check(ID_B2, Length(Frames) = THREE, Format('frames=%d out=%s', [Length(Frames), TDLProxyWire.Latin(Sc.Out)]));
    var ById: array[1..THREE] of string;
    var AllLen: Boolean:= Length(Frames) > 0;
    for var F: TDLProxyFrame in Frames do
    begin
      if (F.Declared <> TEncoding.UTF8.GetByteCount(F.Body)) or (F.Actual <> F.Declared) then
        AllLen:= False;
      var V: TJSONValue:= TJSONObject.ParseJSONValue(F.Body);
      try
        var Id: Integer:= TPxJ.Int(TPxJ.At(V, ['id']), 0);
        if InRange(Id, 1, THREE) then
          ById[Id]:= F.Body;
      finally
        V.Free;
      end;
    end;
    C.Check(ID_B3, AllLen);
    C.Check(ID_B4, ById[1].Contains(INIT_RESULT) and ById[1].Contains('"result"'), ById[1]);
    C.Check(ID_B5, ById[2].Contains(COMP_RESULT), ById[2]);
    C.Check(ID_B6, ById[THREE].Contains('-32601'), ById[THREE]);
    C.Check(ID_B7, Sc.Code = 0, 'code=' + IntToStr(Sc.Code));
    var LogTxt: string:= if TFile.Exists(LogF) then TFile.ReadAllText(LogF) else '';
    C.Check(ID_C1, TRegEx.IsMatch(LogTxt, '(?m)^initialize\t1\r?$', [roIgnoreCase]), LogTxt);
    C.Check(ID_C2, TRegEx.IsMatch(LogTxt, '(?m)^textDocument/completion\t2\r?$', [roIgnoreCase]));
    C.Check(ID_C3, TRegEx.IsMatch(LogTxt, '(?m)^initialized\t-\r?$', [roIgnoreCase]));
    // (e) --merge-diagnostics / --merge-budget-ms are accepted
    var M: TDLProxyRun:= Raw(['lsp', '--proxy', '--merge-diagnostics', '--merge-budget-ms', '0', '--delphi-lsp', C.Stub], [], nil);
    C.Check(ID_E1, M.Code = STUB_EXIT, Format('code=%d err=%s', [M.Code, TDLProxyWire.Latin(M.Err)]));
    C.Check(ID_E2, TDLProxyWire.Latin(M.Out).StartsWith('STUB-PREAMBLE-BEGIN'));
    var EFrame: TBytes:= TDLProxyWire.Frame('{"jsonrpc":"2.0","id":9,"method":"textDocument/hover","params":{}}');
    var MOn: TDLProxyRun:= Raw(['lsp', '--proxy', '--merge-diagnostics', '--delphi-lsp', C.Stub], [], EFrame);
    var MOff: TDLProxyRun:= Raw(ProxyArgs, [], EFrame);
    C.Check(ID_E3, (Length(MOn.Out) > 0) and TDLProxyWire.BytesEqual(MOn.Out, MOff.Out), Format('on=%d off=%d', [Length(MOn.Out), Length(MOff.Out)]));
    var Bogus: TDLProxyRun:= Raw(['lsp', '--proxy', '--merge-bogus', '--delphi-lsp', C.Stub], [], nil);
    C.Check(ID_E4, Bogus.Code = BAD_ARG_EXIT, 'code=' + IntToStr(Bogus.Code));
    // (f) True + EMPTY replacement = decline
    var MEmpty: TDLProxyRun:= Raw(['lsp', '--proxy', '--merge-diagnostics', '--delphi-lsp', C.Stub], ['DRAGLINT_MERGE_TEST_EMPTY_REPLACEMENT=1'], EFrame);
    C.Check(ID_F1, (Length(MEmpty.Out) > 0) and TDLProxyWire.BytesEqual(MEmpty.Out, MOff.Out), Format('empty=%d off=%d', [Length(MEmpty.Out), Length(MOff.Out)]));
    C.Check(ID_F2, TDLProxyWire.Latin(MEmpty.Out).Contains('textDocument/hover'));
    // (d) the four shipped guards, none of the stub env vars set (every DLT.LspProxy child starts without them)
    var Guards: TArray<string>:= [ID_D_RELAY, ID_D_LIFE, ID_D_IDENT, ID_D_TRACE];
    for var G: Integer:= 0 to High(Guards) do
    begin
      var T: TGuardTally:= TGuardTally.Create;
      try
        var Sink: TS6Check:= procedure(const pName: string; pOk: Boolean; const pDetail: string)
          begin
            T.Add(pName, pOk, pDetail);
          end;
        var Work: string:= C.P('guard' + IntToStr(G));
        TDirectory.CreateDirectory(Work);
        case G of
          G_RELAY: TPxSiblings.RelayGuard(C.Exe, C.Stub, Work, Sink);
          G_LIFE: LifecycleGuard(C.Stub, Sink);
          G_IDENT: TS6Play.IdentityGuard(C.Exe, Sink);
        else
          TPxSiblings.TraceGuard(C.Exe, C.Stub, Work, Sink);
        end;
        C.Check(Guards[G], (T.Total > 0) and (T.Failed = ''), Format('checks=%d%s%s', [T.Total, sLineBreak, T.Failed]));
      finally
        T.Free;
      end;
    end;
  finally
    C.Free;
  end;
end;

procedure TDLV170StubModesTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLV170StubModesTest.T1StubModesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1StubModesCheck', [ID_STUB, ID_A1, ID_A2, ID_B1, ID_B2, ID_B3, ID_B4, ID_B5, ID_B6, ID_B7, ID_C1, ID_C2, ID_C3, ID_E1, ID_E2,
    ID_E3, ID_E4, ID_F1, ID_F2, ID_D_RELAY, ID_D_LIFE, ID_D_IDENT, ID_D_TRACE]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLV170StubModesTest);

end.
