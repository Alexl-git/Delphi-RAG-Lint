unit DLT.V169cli168b.ShortestPath;

/// <summary>1.69 CLI168-B GRAPHIFY-5: the MCP `shortest_path` tool answers the fewest-hop call path between two
/// routines -- listed by tools/list, qualified and bare names alike, found false (empty path) backwards or past
/// max_depth, an unknown name an isError answer, a missing endpoint an invalid-params error, and the same path
/// as `drag-lint call-path --json` (both walk DRagLint.Query.CallPath.FindShortestCallPath).</summary>
/// <remarks>Spawned engine only (DLTESTER_ENGINE_EXE): one `serve` session on a scratch 3-unit chain
/// uSpA.RunA -> uSpB.RunB -> uSpC.RunC; no PowerShell. Category v169cli168b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>shortest_path checks; RED on engine 1.68.3 (no such tool).</summary>
  [TestFixture]
  [Category('v169cli168b')]
  TDLTV169Cli168bShortestPathTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture and runs the MCP session and the CLI control once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ShortestPathCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.JSON,
  DLT.Process,
  DLT.T4fs1.Common,
  DLT.T4fs7.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  CHAIN = 'uSpA.RunA,uSpB.RunB,uSpC.RunC';

/// <summary>The "path" array of a shortest_path / call-path answer, comma-joined ('' when absent).</summary>
function PathOf(pO: TJSONValue): string;
begin
  Result:= '';
  for var V: TJSONValue in TT4s1.Arr(pO, 'path') do
    Result:= Result + (if Result = '' then '' else ',') + V.Value;
end;

procedure TDLTV169Cli168bShortestPathTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Keep: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v169cli168b-sp');
  try
    Fx.Put('src\uSpA.pas', 'unit uSpA;'#10'interface'#10'procedure RunA;'#10'implementation'#10'uses uSpB;'#10'procedure RunA;'#10'begin'#10'  RunB;'#10'end;'#10'end.'#10);
    Fx.Put('src\uSpB.pas', 'unit uSpB;'#10'interface'#10'procedure RunB;'#10'implementation'#10'uses uSpC;'#10'procedure RunB;'#10'begin'#10'  RunC;'#10'end;'#10'end.'#10);
    Fx.Put('src\uSpC.pas', 'unit uSpC;'#10'interface'#10'procedure RunC;'#10'implementation'#10'procedure RunC;'#10'begin'#10'end;'#10'end.'#10);
    TT4s1.Idx(Fx, Fx.P('src'), '');
    Assert.IsTrue(TFile.Exists(Fx.Db), 'FATAL: index produced no DB');
    var R: TT4fRpcResult:= TT4fRpc.McpSession(TT3.Exe, Fx.Work, Fx.Db, [TT4s7.InitLine,
      TT4fRpc.Msg(2, 'tools/list', '{}'),
      TT4s7.CallLine(3, 'shortest_path', '{"from":"uSpA.RunA","to":"uSpC.RunC"}'),
      TT4s7.CallLine(4, 'shortest_path', '{"from":"RunA","to":"RunC"}'),
      TT4s7.CallLine(5, 'shortest_path', '{"from":"uSpC.RunC","to":"uSpA.RunA"}'),
      TT4s7.CallLine(6, 'shortest_path', '{"from":"uSpA.RunA","to":"uSpC.RunC","max_depth":1}'),
      TT4s7.CallLine(7, 'shortest_path', '{"from":"No.Such","to":"uSpC.RunC"}'),
      TT4s7.CallLine(8, 'shortest_path', '{"from":"uSpA.RunA"}')], []);
    try
      var Names: string:= ',';
      for var T: TJSONValue in TT4s1.Arr(R.ResultOf(2), 'tools') do
        Names:= Names + TT4s1.Str(T, 'name') + ',';
      FRec.Add('1 tools/list names shortest_path', Names.Contains(',shortest_path,'), 'tools=' + Names);
      var Q: TJSONValue:= TT4s7.ToolJson(R, 3, Keep);  // dl:ok magic-literal@0155 -- JSON-RPC request id
      FRec.Add('2a qualified names: found, path A -> B -> C, hops 2',
        (TT4s1.Str(Q, 'found') = 'true') and (PathOf(Q) = CHAIN) and (TT4s1.Str(Q, 'hops') = '2'),
        'got=' + TT4s7.ToolText(R, 3));  // dl:ok magic-literal@53cc -- JSON-RPC request id
      var B: TJSONValue:= TT4s7.ToolJson(R, 4, Keep);  // dl:ok magic-literal@c238 -- JSON-RPC request id
      FRec.Add('2b bare names give the same path', PathOf(B) = CHAIN, 'got=' + TT4s7.ToolText(R, 4));  // dl:ok magic-literal@6573 -- JSON-RPC request id
      var Back: TJSONValue:= TT4s7.ToolJson(R, 5, Keep);  // dl:ok magic-literal@eda5 -- JSON-RPC request id
      FRec.Add('2c no path backwards: found false, empty path',
        (Back <> nil) and (TT4s1.Str(Back, 'found') = 'false') and (Length(TT4s1.Arr(Back, 'path')) = 0),
        'got=' + TT4s7.ToolText(R, 5));  // dl:ok magic-literal@37f1 -- JSON-RPC request id
      var Cut: TJSONValue:= TT4s7.ToolJson(R, 6, Keep);  // dl:ok magic-literal@5552 -- JSON-RPC request id
      FRec.Add('2d max_depth 1 cuts the 2-hop path', (Cut <> nil) and (TT4s1.Str(Cut, 'found') = 'false'),
        'got=' + TT4s7.ToolText(R, 6));  // dl:ok magic-literal@fed7 -- JSON-RPC request id
      FRec.Add('2e unknown name is an isError answer naming it',
        (TT4s1.Str(R.ResultOf(7), 'isError') = 'true') and TT4s7.ToolText(R, 7).Contains('No.Such'),  // dl:ok magic-literal@75de -- JSON-RPC request id
        'got=' + TT4s7.ToolText(R, 7));  // dl:ok magic-literal@4ab1 -- JSON-RPC request id
      FRec.Add('2f missing to is a JSON-RPC error', R.ErrorOf(8) <> nil);  // dl:ok magic-literal@1820 -- JSON-RPC request id
      var Cli: TDLProcResult:= TT3.Go(Fx, ['call-path', '--from', 'uSpA.RunA', '--to', 'uSpC.RunC', '--json',
        '--db', TT4fDb.Guard(Fx.Db)]);
      var Cj: TJSONValue:= TJSONObject.ParseJSONValue(Cli.StdOut.Trim);
      if Cj <> nil then
        Keep.Add(Cj);
      FRec.Add('CONTROL call-path --json finds A -> B -> C', PathOf(Cj) = CHAIN, 'raw=' + Cli.StdOut.Trim);
      FRec.Add('3 MCP path equals call-path --json', (PathOf(Cj) <> '') and (PathOf(Q) = PathOf(Cj)));
    finally
      R.Free;
    end;
  finally
    Fx.Free;
    Keep.Free;
  end;
end;

procedure TDLTV169Cli168bShortestPathTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV169Cli168bShortestPathTest.T1ShortestPathCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ShortestPathCheck', ['1 tools/list names shortest_path',
    '2a qualified names: found, path A -> B -> C, hops 2',
    '2b bare names give the same path',
    '2c no path backwards: found false, empty path',
    '2d max_depth 1 cuts the 2-hop path',
    '2e unknown name is an isError answer naming it',
    '2f missing to is a JSON-RPC error',
    'CONTROL call-path --json finds A -> B -> C',
    '3 MCP path equals call-path --json']);
  TDUnitX.RegisterTestFixture(TDLTV169Cli168bShortestPathTest);

end.
