unit DLT.T4fs3.LspFeatureRegistryGuard;

/// <summary>Twin of run_lsp_feature_registry_guard.ps1 (S0): the LSP feature registry is wired end to end (initialize carries capabilities.draglint.ping, draglint/ping answers pong with the --version banner's version and a history-free `stores` count, draglint/nosuch stays -32601) and the refactor changed no existing answer (hover / definition / references / callerCounts bodies equal the baseline recorded from the pre-change engine, tests\autotest\fixtures\lsp\s0-baseline.json), and a raising feature answers -32603 and leaves the server alive.</summary>
/// <remarks>Same 25 checks as the runner (1:1). The runner compared the PowerShell re-serialisation of each reply byte for byte (case-insensitively); the twin compares the JSON structure after the same normalisation (fixture path -> file:///&lt;SRC&gt;/, defaults file -> &lt;DEFAULTS&gt;, callerCounts as a set), parsing the baseline file with System.JSON. One scripted LSP session (ids 11..20) plus two raise sessions (DRAGLINT_LSP_TEST_RAISE set / unset), spawned private engine on a scratch fixture DB; DRAGLINT_CONTEXT_DEFAULTS points at a missing file for the whole fixture. Category t4fs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_feature_registry_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs3')]
  TDLT4fs3LspFeatureRegistryGuardTest = class
  strict private
    FRec: TC4Rec;
    procedure CheckBaseline(pR: TObject);
    procedure CheckRaise(pFx: TObject);
  public
    /// <summary>Runs the sessions once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LspFeatureRegistryCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common,
  DLT.T4fs3.Common;

const
  IdPing = 11;
  IdNoSuch = 12;
  IdHoverCall = 13;
  IdHoverBlank = 14;
  IdDef = 15;
  IdRefsDecl = 16;
  IdRefsNoDecl = 17;
  IdCounts = 18;
  IdLoose = 19;
  IdPing2 = 20;
  LooseSrc = 'unit uLoose;'#10#10'interface'#10#10'procedure LooseProc;'#10#10'implementation'#10#10'procedure LooseProc;'#10'begin'#10'end;'#10#10'end.'#10;

/// <summary>The canonical text of a JSON value: parsed and re-serialised by the same writer ('null' for nil).</summary>
function Canon(const pText: string): string;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pText);
  try
    Result:= (if V = nil then '<unparseable>' else V.ToString);
  finally
    V.Free;
  end;
end;

/// <summary>The runner's Normalise: the result text with the per-run paths blanked.</summary>
function Normalise(pV: TJSONValue): string;
begin
  Result:= (if pV = nil then 'null' else pV.ToString);
  Result:= TRegEx.Replace(Result, 'file:///[^"]*?/src/', 'file:///<SRC>/');
  Result:= TRegEx.Replace(Result, 'libraries\.Win64\.libraryDb in [^"]*?\.json', 'libraries.Win64.libraryDb in <DEFAULTS>');
end;

/// <summary>A callerCounts-style result compared as a SET: its counts elements, sorted.</summary>
function CountsSet(const pText: string): string;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pText);
  try
    var L: TStringList:= TStringList.Create;
    try
      L.Sorted:= True;
      L.Duplicates:= dupAccept;
      for var E: TJSONValue in TT4s3.Elems(TT4s3.Path(V, 'counts')) do
        L.Add(E.ToString);
      Result:= L.CommaText;
    finally
      L.Free;
    end;
  finally
    V.Free;
  end;
end;

procedure TDLT4fs3LspFeatureRegistryGuardTest.CheckBaseline(pR: TObject);
const
  Names: array[0..5] of string = ('hover (call site)', 'hover (blank line, null)', 'definition', 'references +decl', 'references -decl', 'callerCounts');
  Ids: array[0..5] of Integer = (IdHoverCall, IdHoverBlank, IdDef, IdRefsDecl, IdRefsNoDecl, IdCounts);
  Keys: array[0..5] of string = ('4', '5', '6', '7', '8', '9');
begin
  var R: TT4fRpcResult:= TT4fRpcResult(pR);
  var Base: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TDLPaths.Repo('tests\autotest\fixtures\lsp\s0-baseline.json'), TEncoding.ASCII));
  try
    for var I: Integer:= 0 to High(Names) do
    begin
      var Want: string:= TT4s1.Str(Base, Keys[I]);
      var Got: string:= Normalise(R.ResultOf(Ids[I]));
      var Same: Boolean:= (if I = High(Names) then CountsSet(Want) = CountsSet(Got) else Canon(Want) = Canon(Got));
      FRec.Add(Names[I] + ' unchanged', Same, #13#10'      want=' + Want + #13#10'      got =' + Got);
    end;
    FRec.Add('CONTROL: baseline hover has markdown', TT4s1.Str(Base, '4').Contains('Thrice'));
    FRec.Add('CONTROL: baseline definition has a location', TT4s1.Str(Base, '6').Contains('uLens.pas'));
    FRec.Add('CONTROL: baseline callerCounts has a 3', TT4s1.Str(Base, '9').Contains('"count":3'));
  finally
    Base.Free;
  end;
end;

procedure TDLT4fs3LspFeatureRegistryGuardTest.CheckRaise(pFx: TObject);
begin
  var Fx: TC4Fx:= TC4Fx(pFx);
  var Stdin: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(0, 'draglint/testRaise', '{}')) + TT4fRpc.Frame(TT4fRpc.Msg(2, 'draglint/testRaise', '{}')) + TT4fRpc.Frame(TT4fRpc.Msg(3, 'draglint/ping', '{}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(4, 'shutdown', '{}')) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}'));
  SetEnvironmentVariable('DRAGLINT_LSP_TEST_RAISE', '1');
  var Rh: TT4fRpcResult;
  try
    Rh:= TT4fRpc.Script(TT3.Exe, ['lsp', '--db', TT4fDb.Guard(Fx.Db)], Stdin, Fx.Work, True);
  finally
    SetEnvironmentVariable('DRAGLINT_LSP_TEST_RAISE', nil);
  end;
  try
    FRec.Add('S8: the raising feature answers error -32603', TT4s1.Str(Rh.ErrorOf(2), 'code') = '-32603', TT4s3.ErrText(Rh, 2));
    FRec.Add('S8: the server is still alive -- the next request (ping) is answered', TT4s1.Str(Rh.ResultOf(3), 'pong') = 'true');  // dl:ok magic-literal@1fa7 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
    FRec.Add('S8: shutdown still answered after the failure', Rh.Response(4) <> nil);  // dl:ok magic-literal@7bc0 -- REVIEWED 2026-12-08 DTEST4F: expected fixture literal, line number, column or LSP request id copied from the runner check
    FRec.Add('S8: a raising NOTIFICATION is logged to stderr (not swallowed silently)', Rh.Proc.StdErr.Contains('draglint/testRaise raised ETestRaise'), Rh.Proc.StdErr.Trim);
  finally
    Rh.Free;
  end;
  var Rn: TT4fRpcResult:= TT4fRpc.Script(TT3.Exe, ['lsp', '--db', TT4fDb.Guard(Fx.Db)], Stdin, Fx.Work, True);
  try
    FRec.Add('S8 CONTROL: without the test env var the hook does not exist (-32601)', TT4s1.Str(Rn.ErrorOf(2), 'code') = '-32601', TT4s3.ErrText(Rn, 2));
  finally
    Rn.Free;
  end;
end;

procedure TDLT4fs3LspFeatureRegistryGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs3-freg');
  SetEnvironmentVariable('DRAGLINT_CONTEXT_DEFAULTS', PChar(Fx.P('no-defaults.json')));
  try
    Fx.Put('src\uLens.pas', LensSrc);
    Fx.Put('loose\uLoose.pas', LooseSrc);
    FRec.Add('fixture indexed', (TT4s1.Idx(Fx, Fx.P('src'), '') = 0) and TFile.Exists(Fx.Db));
    var Banner: string:= TT3.Go(Fx, ['--version']).StdOut.Replace(#13#10, #10).Split([#10])[0];
    var M: TMatch:= TRegEx.Match(Banner, '^drag-lint\s+(\S+)');
    var Ver: string:= (if M.Success then M.Groups[1].Value else '');
    FRec.Add('the --version banner names a version', Ver <> '', 'banner=''' + Banner + '''');
    var CallLine: Integer:= TT4s3.LineRx(LensSrc, '^\s*T\.Thrice;');
    var BlankLine: Integer:= TT4s3.LineRx(LensSrc, '^$');
    var CallCol: Integer:= TT4s1.LineAt(LensSrc, CallLine).IndexOf('Thrice') + 1;
    var Uri: string:= TT4fRpc.FileUri(Fx.P('src\uLens.pas'));
    var LUri: string:= TT4fRpc.FileUri(Fx.P('loose\uLoose.pas'));
    var LooseLine: Integer:= TT4s3.LineRx(LooseSrc, '^procedure LooseProc;');
    var Td: string:= '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + '}';
    var Pos: string:= ',"position":{"line":' + IntToStr(CallLine) + ',"character":' + IntToStr(CallCol) + '}';
    var R: TT4fRpcResult:= TT4s1.Lsp(Fx, [
      TT4fLspReq.Req('draglint/ping', '{}'), TT4fLspReq.Req('draglint/nosuch', '{}'),
      TT4fLspReq.Req('textDocument/hover', Td + Pos + '}'),
      TT4fLspReq.Req('textDocument/hover', TT4fRpc.PosParams(Uri, BlankLine, 0)),
      TT4fLspReq.Req('textDocument/definition', Td + Pos + '}'),
      TT4fLspReq.Req('textDocument/references', Td + Pos + ',"context":{"includeDeclaration":true}}'),
      TT4fLspReq.Req('textDocument/references', Td + Pos + ',"context":{"includeDeclaration":false}}'),
      TT4fLspReq.Req('draglint/callerCounts', Td + '}'),
      TT4fLspReq.Req('textDocument/hover', TT4fRpc.PosParams(LUri, LooseLine, TT4s1.LineAt(LooseSrc, LooseLine).IndexOf('LooseProc') + 1)),
      TT4fLspReq.Req('draglint/ping', '{}')]);
    try
      FRec.Add('initialize answered', R.ResultOf(1) <> nil);
      FRec.Add('capabilities.draglint.ping == true (added by the Ping feature)', TT4s1.Str(R.ResultOf(1), 'capabilities.draglint.ping') = 'true');
      FRec.Add('CONTROL: built-in capabilities still present (hoverProvider)', TT4s1.Str(R.ResultOf(1), 'capabilities.hoverProvider') = 'true');
      FRec.Add('draglint/ping answers pong=true', TT4s1.Str(R.ResultOf(IdPing), 'pong') = 'true', TT4s3.ErrText(R, IdPing));
      FRec.Add('draglint/ping version equals the --version banner', (TT4s1.Str(R.ResultOf(IdPing), 'version') = Ver) and (Ver <> ''),
        'banner=' + Ver + ' got=' + TT4s1.Str(R.ResultOf(IdPing), 'version'));
      FRec.Add('CONTROL: ping reports stores = 1 before any loose file', TT4s1.Str(R.ResultOf(IdPing), 'stores') = '1', 'stores=' + TT4s1.Str(R.ResultOf(IdPing), 'stores'));
      FRec.Add('CONTROL: the loose file was indexed (hover names LooseProc)', (R.Response(IdLoose) <> nil) and R.Response(IdLoose).ToString.Contains('LooseProc'));
      FRec.Add('Stores excludes the cached loose-file index (stores still 1)', TT4s1.Str(R.ResultOf(IdPing2), 'stores') = '1', 'stores=' + TT4s1.Str(R.ResultOf(IdPing2), 'stores'));
      FRec.Add('NEGATIVE CONTROL: draglint/nosuch is still -32601', TT4s1.Str(R.ErrorOf(IdNoSuch), 'code') = '-32601', TT4s3.ErrText(R, IdNoSuch));
      CheckBaseline(R);
    finally
      R.Free;
    end;
    CheckRaise(Fx);
  finally
    SetEnvironmentVariable('DRAGLINT_CONTEXT_DEFAULTS', nil);
    Fx.Free;
  end;
end;

procedure TDLT4fs3LspFeatureRegistryGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs3LspFeatureRegistryGuardTest.T1LspFeatureRegistryCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LspFeatureRegistryCheck', ['fixture indexed', 'the --version banner names a version', 'initialize answered',
    'capabilities.draglint.ping == true (added by the Ping feature)', 'CONTROL: built-in capabilities still present (hoverProvider)', 'draglint/ping answers pong=true',
    'draglint/ping version equals the --version banner', 'CONTROL: ping reports stores = 1 before any loose file', 'CONTROL: the loose file was indexed (hover names LooseProc)',
    'Stores excludes the cached loose-file index (stores still 1)', 'NEGATIVE CONTROL: draglint/nosuch is still -32601', 'hover (call site) unchanged',
    'hover (blank line, null) unchanged', 'definition unchanged', 'references +decl unchanged', 'references -decl unchanged', 'callerCounts unchanged',
    'CONTROL: baseline hover has markdown', 'CONTROL: baseline definition has a location', 'CONTROL: baseline callerCounts has a 3',
    'S8: the raising feature answers error -32603', 'S8: the server is still alive -- the next request (ping) is answered', 'S8: shutdown still answered after the failure',
    'S8: a raising NOTIFICATION is logged to stderr (not swallowed silently)', 'S8 CONTROL: without the test env var the hook does not exist (-32601)']);
  TDUnitX.RegisterTestFixture(TDLT4fs3LspFeatureRegistryGuardTest);

end.
