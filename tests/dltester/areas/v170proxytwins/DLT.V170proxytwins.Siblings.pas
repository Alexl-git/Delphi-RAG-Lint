unit DLT.V170proxytwins.Siblings;

/// <summary>The bodies of run_lsp_proxy_relay_guard.ps1 and run_lsp_proxy_trace_guard.ps1, ported check for check so the stub-modes twin
/// runs them in its section (d) instead of calling pwsh (the lifecycle and byte-identity bodies live in their own twins:
/// DLT.T4fs4.LspProxyLifecycleGuard.LifecycleGuard and TS6Play.IdentityGuard).</summary>
/// <remarks>Relay: byte identity with a direct stub connection across a write split inside the second header, the preamble / messages /
/// trailer named, stderr from the child and exit 0 after shutdown, an unspawnable child fails, the default child is bin64\DelphiLSP.exe,
/// a 300 KB message survives. Trace: --trace records both directions and does not perturb the relay, an answered request is traced C&gt;P
/// before its P&gt;C reply, no trace without --trace. Not thread-safe.</remarks>

interface

uses
  DLT.T4fs6.ProxyPlay;

type
  /// <summary>The two sibling guard bodies.</summary>
  TPxSiblings = class
  public
    /// <summary>The body of run_lsp_proxy_relay_guard.ps1 (cases A to F).</summary>
    /// <param name="pExe">The engine.</param>
    /// <param name="pStub">The stub server.</param>
    /// <param name="pWork">A scratch folder of the caller.</param>
    /// <param name="pCheck">Receives every check, named as in the runner.</param>
    class procedure RelayGuard(const pExe, pStub, pWork: string; const pCheck: TS6Check);
    /// <summary>The body of run_lsp_proxy_trace_guard.ps1.</summary>
    /// <param name="pExe">The engine.</param>
    /// <param name="pStub">The stub server.</param>
    /// <param name="pWork">A scratch folder of the caller, holding nothing else (the stray-trace check lists it).</param>
    /// <param name="pCheck">Receives every check, named as in the runner.</param>
    class procedure TraceGuard(const pExe, pStub, pWork: string; const pCheck: TS6Check);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.LspProxy;

const
  RELAY_TIMEOUT_MS = 20000;
  PAUSE_MS = 250;
  SPLIT_IN_HEADER = 8;
  BIG_PAD = 300000;
  BIG_SPLIT = 100000;
  HEX_SHORT = 24;
  HEX_LONG = 60;
  PREVIEW = 40;
  STUDIO64 = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin64\DelphiLSP.exe';  // dl:ok hardcoded-absolute-path@0408 -- REVIEWED 2026-12-18 PROXYTWINS:

function Hex(const pB: TBytes; pMax: Integer): string;
begin
  if Length(pB) = 0 then
    Exit('<empty>');
  var N: Integer:= if Length(pB) < pMax then Length(pB) else pMax;
  var Parts: TArray<string>;
  SetLength(Parts, N);
  for var I: Integer:= 0 to N - 1 do
    Parts[I]:= IntToHex(pB[I], 2).ToLower;
  Result:= string.Join('', Parts) + Format(' (%d bytes)', [Length(pB)]);
end;

function Run(const pExe: string; const pArgs: array of string; const pWork: string; const pEnv: array of string; const pC1, pC2: TBytes;
  pPauseMs: Integer): TDLProxyRun;
begin
  Result:= TDLProxyWire.Invoke(pExe, pArgs, pWork, pEnv, pC1, pC2, pPauseMs, 0, RELAY_TIMEOUT_MS);
end;

class procedure TPxSiblings.RelayGuard(const pExe, pStub, pWork: string; const pCheck: TS6Check);
begin
  pCheck('LspStubServer.dpr builds (Win64)', TFile.Exists(pStub), pStub);
  if not TFile.Exists(pStub) then
    Exit;
  var Body1: string:= '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}';
  var Body2: string:= '{"jsonrpc":"2.0","id":2,"method":"shutdown","params":null}';
  var Msg1: string:= 'Content-Length: ' + IntToStr(Length(Body1)) + #13#10#13#10 + Body1;
  var Msg2: string:= 'Content-Length: ' + IntToStr(Length(Body2)) + #13#10#13#10 + Body2;
  var All: TBytes:= TEncoding.ASCII.GetBytes(Msg1 + Msg2);
  var SplitAt: Integer:= Length(Msg1) + SPLIT_IN_HEADER;  // inside "Content-Length:" of the second message
  var Chunk1: TBytes:= Copy(All, 0, SplitAt);
  var Chunk2: TBytes:= Copy(All, SplitAt, Length(All) - SplitAt);
  var ProxyArgs: TArray<string>:= ['lsp', '--proxy', '--delphi-lsp', pStub];
  // CASE A: byte-identity against a direct connection
  var Direct: TDLProxyRun:= Run(pStub, [], pWork, [], Chunk1, Chunk2, PAUSE_MS);
  var Proxy: TDLProxyRun:= Run(pExe, ProxyArgs, pWork, [], Chunk1, Chunk2, PAUSE_MS);
  pCheck('direct run produced output', Length(Direct.Out) > 0, Hex(Direct.Out, HEX_LONG));
  pCheck('proxy  run produced output', Length(Proxy.Out) > 0, Hex(Proxy.Out, HEX_LONG));
  pCheck('stdout is byte-identical to a direct connection', TDLProxyWire.BytesEqual(Direct.Out, Proxy.Out),
    'direct=' + Hex(Direct.Out, HEX_SHORT) + ' proxy=' + Hex(Proxy.Out, HEX_SHORT));
  // CASE B: what the identity actually contains
  var ProxyText: string:= TDLProxyWire.Latin(Proxy.Out);
  pCheck('the child-to-client direction carried the preamble', ProxyText.StartsWith('STUB-PREAMBLE-BEGIN'), 'got: ' + ProxyText.Substring(0, PREVIEW));
  pCheck('the client-to-child direction carried message 1', ProxyText.Contains(Msg1), 'echoed body of the first framed message');
  pCheck('the client-to-child direction carried message 2 across the split', ProxyText.Contains(Msg2), 'the message whose header was cut in two');
  pCheck('the stream ended with the trailer', ProxyText.EndsWith('STUB-TRAILER-END'), 'nothing was dropped at EOF');
  // CASE C: stderr from the child; after the client's shutdown the proxy exits 0
  var Err: string:= TEncoding.ASCII.GetString(Proxy.Err);
  pCheck('the child stderr line reached the client', TRegEx.IsMatch(Err, 'STUB-STDERR-LINE', [roIgnoreCase]), 'got: ' + Err.Trim);
  pCheck('after shutdown the proxy exits 0', Proxy.Code = 0, 'got: ' + IntToStr(Proxy.Code));
  pCheck('stderr names the child''s exit code 0x0000002A', Err.Contains('drag-lint lsp --proxy: DelphiLSP exited with code 0x0000002A after the ' +
    'client''s shutdown request; the session ended cleanly, so the proxy exits 0.'), 'got: ' + Err.Trim);
  // CASE D: criterion 3 -- an unspawnable child FAILS, it does not idle
  var Dead: TDLProxyRun:= Run(pExe, ['lsp', '--proxy', '--delphi-lsp', TPath.Combine(pWork, 'no-such-lsp.exe')], pWork, [], Chunk1, nil, 0);
  var DeadErr: string:= TEncoding.ASCII.GetString(Dead.Err);
  pCheck('exit code is non-zero', Dead.Code <> 0, 'got: ' + IntToStr(Dead.Code));
  pCheck('a diagnostic naming the path went to stderr', TRegEx.IsMatch(DeadErr, 'no-such-lsp\.exe', [roIgnoreCase]), 'got: ' + DeadErr.Trim);
  pCheck('nothing was written to stdout', Length(Dead.Out) = 0, Hex(Dead.Out, HEX_LONG));
  // CASE E: criterion 7 -- the default child is bin64\DelphiLSP.exe
  if TFile.Exists(STUDIO64) then
    pCheck('bin64\DelphiLSP.exe is present on this machine', True, STUDIO64)
  else
  begin
    var NoStudio: TDLProxyRun:= Run(pExe, ['lsp', '--proxy'], pWork, [], Chunk1, nil, 0);
    var NsErr: string:= TEncoding.ASCII.GetString(NoStudio.Err);
    pCheck('without Studio, the relay reports bin64\DelphiLSP.exe and exits non-zero', (NoStudio.Code <> 0) and TRegEx.IsMatch(NsErr, 'bin64', [roIgnoreCase]),
      'got: ' + NsErr.Trim);
  end;
  // CASE F: a message far larger than one pipe read, split mid-BODY
  var BigBody: string:= '{"jsonrpc":"2.0","id":9,"method":"big","params":{"pad":"' + StringOfChar('x', BIG_PAD) + '"}}';
  var BigBytes: TBytes:= TEncoding.ASCII.GetBytes('Content-Length: ' + IntToStr(Length(BigBody)) + #13#10#13#10 + BigBody);
  var BigC1: TBytes:= Copy(BigBytes, 0, BIG_SPLIT);
  var BigC2: TBytes:= Copy(BigBytes, BIG_SPLIT, Length(BigBytes) - BIG_SPLIT);
  var BigDirect: TDLProxyRun:= Run(pStub, [], pWork, [], BigC1, BigC2, PAUSE_MS);
  var BigProxy: TDLProxyRun:= Run(pExe, ProxyArgs, pWork, [], BigC1, BigC2, PAUSE_MS);
  pCheck('the large message survived the relay intact', TDLProxyWire.BytesEqual(BigDirect.Out, BigProxy.Out),
    Format('direct=%db proxy=%db', [Length(BigDirect.Out), Length(BigProxy.Out)]));
  pCheck('nothing was truncated', Length(BigProxy.Out) = Length(BigDirect.Out), Format('expected %d bytes', [Length(BigDirect.Out)]));
  pCheck('the whole 300 KB body came back', TDLProxyWire.Latin(BigProxy.Out).Contains(BigBody), 'body echoed in full');
end;

class procedure TPxSiblings.TraceGuard(const pExe, pStub, pWork: string; const pCheck: TS6Check);
begin
  pCheck('LspStubServer.exe built', TFile.Exists(pStub), pStub);
  if not TFile.Exists(pStub) then
    Exit;
  var Body: string:= '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}';
  var Bytes: TBytes:= TEncoding.ASCII.GetBytes('Content-Length: ' + IntToStr(Length(Body)) + #13#10#13#10 + Body);
  var Trace: string:= TPath.Combine(pWork, 'session.trace');
  var Plain: TDLProxyRun:= Run(pExe, ['lsp', '--proxy', '--delphi-lsp', pStub], pWork, [], Bytes, nil, 0);
  var Traced: TDLProxyRun:= Run(pExe, ['lsp', '--proxy', '--delphi-lsp', pStub, '--trace', Trace], pWork, [], Bytes, nil, 0);
  // THE TRACE
  pCheck('a trace file is written', TFile.Exists(Trace), Trace);
  var Txt: string:= if TFile.Exists(Trace) then TFile.ReadAllText(Trace) else '';
  pCheck('it is not empty', Txt.Length > 0, Format('%d char(s)', [Txt.Length]));
  pCheck('it records the CLIENT -> SERVER direction', TRegEx.IsMatch(Txt, 'C>S', [roIgnoreCase]), '');
  pCheck('it records the SERVER -> CLIENT direction', TRegEx.IsMatch(Txt, 'S>C', [roIgnoreCase]),
    'both pumps must be traced -- one of them runs on the main thread, the other on a pump thread');
  pCheck('it contains the relayed payload verbatim', TRegEx.IsMatch(Txt, 'initialize', [roIgnoreCase]), '');
  // AND IT DOES NOT PERTURB THE RELAY
  pCheck('the traced run produced output at all', Length(Traced.Out) > 0, Hex(Traced.Out, HEX_SHORT));
  pCheck('tracing OFF and ON relay identical bytes', TDLProxyWire.BytesEqual(Plain.Out, Traced.Out),
    'off=' + Hex(Plain.Out, HEX_SHORT) + ' on=' + Hex(Traced.Out, HEX_SHORT));
  // A PROXY-ANSWERED REQUEST: C>P IS TRACED BEFORE ITS P>C REPLY (inline answer on the C>S pump)
  var RefBody: string:= '{"jsonrpc":"2.0","id":9,"method":"textDocument/references","params":{"textDocument":{"uri":"file:///C:/none/X.pas"},' +
    '"position":{"line":0,"character":0}}}';
  var RefBytes: TBytes:= TEncoding.ASCII.GetBytes('Content-Length: ' + IntToStr(Length(RefBody)) + #13#10#13#10 + RefBody);
  var Trace2: string:= TPath.Combine(pWork, 'answered.trc');
  var Ans: TDLProxyRun:= Run(pExe, ['lsp', '--proxy', '--merge-definition', '--db', TPath.Combine(pWork, 'no-such.sqlite'), '--delphi-lsp', pStub,
    '--trace', Trace2], pWork, ['DRAGLINT_MERGE_TEST_ANSWER_INLINE=1'], RefBytes, nil, 0);
  var Txt2: string:= if TFile.Exists(Trace2) then TFile.ReadAllText(Trace2) else '';
  var ICP: Integer:= Txt2.IndexOf('===== C>P ');
  var IPC: Integer:= Txt2.IndexOf('===== P>C ');
  pCheck('the answered request is traced as C>P', ICP >= 0, '');
  pCheck('its reply is traced as P>C', IPC >= 0, 'out=' + TEncoding.ASCII.GetString(Ans.Out));
  pCheck('C>P comes BEFORE P>C in the trace', (ICP >= 0) and (IPC > ICP), Format('C>P at %d, P>C at %d', [ICP, IPC]));
  // OFF BY DEFAULT
  var Stray: TArray<string>:= nil;
  for var F: string in TDirectory.GetFiles(pWork, '*.trace') do
    if not SameText(TPath.GetFullPath(F), TPath.GetFullPath(Trace)) then
      Stray:= Stray + [F];
  pCheck('no trace file appears without --trace', Length(Stray) = 0,
    'a diagnostic that writes to disk unasked is a surprise in a live IDE session' + (if Length(Stray) > 0 then ' -- found: ' + string.Join(', ', Stray) else ''));
end;

end.
