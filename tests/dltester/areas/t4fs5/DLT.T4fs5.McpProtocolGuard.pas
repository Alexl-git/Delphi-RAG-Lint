unit DLT.T4fs5.McpProtocolGuard;

/// <summary>Twin of run_mcp_protocol_guard.ps1: every JSON-RPC method a real MCP client issues (initialize, ping, tools/list, prompts/list, resources/list, resources/templates/list, resources/read) gets a SPEC-SHAPED result, serverInfo.version equals DRAGLINT_VERSION read from DRagLint.Core.Model.pas, and HandleInitialize references the constant instead of a literal.</summary>
/// <remarks>Same 20 checks as the runner (1:1). One `serve` (MCP JSON lines) session, stdin from a file, spawned private engine, on a scratch fixture DB (the runner's tests\calls.sqlite is only a stand-in database for serve; its content is not asserted). The static arm reads src\mcp\DRagLint.MCP.Server.pas and src\core\DRagLint.Core.Model.pas (repo files, read-only). Category t4fs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_mcp_protocol_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs5')]
  TDLT4fs5McpProtocolGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the serve session once and reads the two source files.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1McpProtocolCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  Lines: array[0..7] of string = (
    '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"guard","version":"1"}}}',
    '{"jsonrpc":"2.0","method":"notifications/initialized"}',
    '{"jsonrpc":"2.0","id":2,"method":"ping","params":{}}',
    '{"jsonrpc":"2.0","id":3,"method":"tools/list","params":{}}',
    '{"jsonrpc":"2.0","id":4,"method":"prompts/list","params":{}}',
    '{"jsonrpc":"2.0","id":5,"method":"resources/list","params":{}}',
    '{"jsonrpc":"2.0","id":6,"method":"resources/templates/list","params":{}}',
    '{"jsonrpc":"2.0","id":7,"method":"resources/read","params":{"uri":"file:///nope"}}');

/// <summary>True when the object has a member named pKey (a path with dots is allowed).</summary>
function Has(pO: TJSONValue; const pKey: string): Boolean;
begin
  Result:= (pO <> nil) and (pO.FindValue(pKey) <> nil);
end;

procedure TDLT4fs5McpProtocolGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Model: string:= TFile.ReadAllText(TDLPaths.Repo('src\core\DRagLint.Core.Model.pas'), TEncoding.ANSI);
  var VerM: TMatch:= TRegEx.Match(Model, '(?m)^\s*DRAGLINT_VERSION\s*=\s*''([^'']+)''');
  FRec.Add('read DRAGLINT_VERSION out of Core.Model', VerM.Success);
  var Expect: string:= (if VerM.Success then VerM.Groups[1].Value else '');
  var Fx: TC4Fx:= TC4Fx.Create('t4fs5-mcp');
  try
    Fx.Put('src\uMcp.pas', 'unit uMcp;'#10'interface'#10'procedure Hello;'#10'implementation'#10'procedure Hello;'#10'begin'#10'end;'#10'end.'#10);
    TT4s1.Idx(Fx, Fx.P('src'), '');
    var R: TT4fRpcResult:= TT4fRpc.McpSession(TT3.Exe, Fx.Work, Fx.Db, Lines, []);
    try
      FRec.Add('serve exited cleanly', R.Proc.ExitCode = 0, 'exit=' + IntToStr(R.Proc.ExitCode));
      var Replies: Integer:= 0;
      for var M: TJSONObject in R.Messages do
        if M.GetValue('id') <> nil then
          Inc(Replies);
      FRec.Add('got a reply for every request that carried an id', Replies = 7, 'replies=' + IntToStr(Replies));
      var I: TJSONObject:= R.Response(1);
      FRec.Add('initialize replied', I <> nil);
      FRec.Add('initialize declares the tools capability', Has(I, 'result.capabilities.tools'));
      FRec.Add('serverInfo.name is drag-lint', TT4s1.Str(I, 'result.serverInfo.name') = 'drag-lint', 'got=' + TT4s1.Str(I, 'result.serverInfo.name'));
      FRec.Add('serverInfo.version matches DRAGLINT_VERSION', (Expect <> '') and (TT4s1.Str(I, 'result.serverInfo.version') = Expect),
        'got=' + TT4s1.Str(I, 'result.serverInfo.version') + ' expected=' + Expect);
      FRec.Add('ping returns a result (not an error)', Has(R.Response(2), 'result') and not Has(R.Response(2), 'error'));
      var Tools: TArray<TJSONValue>:= TT4s1.Arr(R.Response(3), 'result.tools');
      FRec.Add('tools/list returns a non-empty tools array', Length(Tools) > 0, 'count=' + IntToStr(Length(Tools)));
      var Bad: string:= '';
      for var T: TJSONValue in Tools do
        if not (Has(T, 'name') and Has(T, 'description') and Has(T, 'inputSchema')) then
          Bad:= Bad + (if Bad = '' then '' else ',') + TT4s1.Str(T, 'name');
      FRec.Add('every tool is self-describing (name+description+inputSchema)', Bad = '', 'malformed=' + Bad);
      FRec.Add('prompts/list returns a prompts array', Has(R.Response(4), 'result.prompts'));
      FRec.Add('resources/list returns a resources array', Has(R.Response(5), 'result.resources'), 'keys=' + (if Has(R.Response(5), 'result') then R.Response(5).FindValue('result').ToString else '<no result>'));
      FRec.Add('resources/list does NOT answer with a prompts key', not Has(R.Response(5), 'result.prompts'));
      FRec.Add('resources/templates/list is not method-not-found', TT4s1.Str(R.Response(6), 'error.code') <> '-32601', 'code=' + TT4s1.Str(R.Response(6), 'error.code'));
      FRec.Add('resources/templates/list returns a resourceTemplates array', Has(R.Response(6), 'result.resourceTemplates'));
      FRec.Add('resources/read is not method-not-found', TT4s1.Str(R.Response(7), 'error.code') <> '-32601', 'code=' + TT4s1.Str(R.Response(7), 'error.code'));
      FRec.Add('resources/read reports resource-not-found (-32002)', TT4s1.Str(R.Response(7), 'error.code') = '-32002', 'code=' + TT4s1.Str(R.Response(7), 'error.code'));
    finally
      R.Free;
    end;
  finally
    Fx.Free;
  end;
  var Src: string:= TFile.ReadAllText(TDLPaths.Repo('src\mcp\DRagLint.MCP.Server.pas'), TEncoding.ANSI);
  var Init: string:= TRegEx.Match(Src, 'procedure TMCPServer\.HandleInitialize.*?\r?\nend;', [roSingleLine]).Value;
  FRec.Add('located HandleInitialize', Init <> '');
  FRec.Add('HandleInitialize references DRAGLINT_VERSION', Init.Contains('DRAGLINT_VERSION'));
  FRec.Add('HandleInitialize hardcodes no x.y.z version string', not TRegEx.IsMatch(Init, '''\d+\.\d+\.\d+[^'']*'''), TRegEx.Match(Init, '''\d+\.\d+\.\d+[^'']*''').Value);
end;

procedure TDLT4fs5McpProtocolGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs5McpProtocolGuardTest.T1McpProtocolCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1McpProtocolCheck', ['read DRAGLINT_VERSION out of Core.Model', 'serve exited cleanly', 'got a reply for every request that carried an id', 'initialize replied',
    'initialize declares the tools capability', 'serverInfo.name is drag-lint', 'serverInfo.version matches DRAGLINT_VERSION', 'ping returns a result (not an error)',
    'tools/list returns a non-empty tools array', 'every tool is self-describing (name+description+inputSchema)', 'prompts/list returns a prompts array',
    'resources/list returns a resources array', 'resources/list does NOT answer with a prompts key', 'resources/templates/list is not method-not-found',
    'resources/templates/list returns a resourceTemplates array', 'resources/read is not method-not-found', 'resources/read reports resource-not-found (-32002)',
    'located HandleInitialize', 'HandleInitialize references DRAGLINT_VERSION', 'HandleInitialize hardcodes no x.y.z version string']);
  TDUnitX.RegisterTestFixture(TDLT4fs5McpProtocolGuardTest);

end.
