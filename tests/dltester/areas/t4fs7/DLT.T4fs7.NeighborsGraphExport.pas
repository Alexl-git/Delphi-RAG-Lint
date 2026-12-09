unit DLT.T4fs7.NeighborsGraphExport;

/// <summary>Twin of run_mcp_neighbors_graph_export.ps1: the MCP initialize reply carries the "drag-lint first" instructions, the get_neighbors tool answers the call-graph neighbourhood of a symbol (hop 0 seed, hop 1 caller and callee, hops 2 a superset, an unknown qname gives an empty list), and `graph --format json` / `html` export the unit graph while any other format exits 2.</summary>
/// <remarks>Same 12 checks as the runner (1:1). The `serve` session is spawned with its stdin read from a file (TT4fRpc.McpSession) on a scratch fixture DB; the graph exports are spawned CLI calls. Check 3e reads the CLI source units like the runner (the json edge writer must go through JsonEscape). Category t4fs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_mcp_neighbors_graph_export.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs7')]
  TDLT4fs7NeighborsGraphExportTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1NeighborsGraphExportCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  System.IOUtils,
  System.Generics.Collections,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T4fs1.Common,
  DLT.T4fs7.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

function Qnames(pO: TJSONValue): string;
begin
  Result:= '';
  for var V: TJSONValue in TT4s1.Arr(pO, 'neighbors') do
    Result:= Result + ',' + TT4s1.Str(V, 'qname');
  Result:= Result + ',';
end;

procedure TDLT4fs7NeighborsGraphExportTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Keep: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs7-nbr');
  try
    Fx.Put('src\uNbA.pas', 'unit uNbA;'#10'interface'#10'procedure RunA;'#10'implementation'#10'uses uNbB;'#10'procedure RunA;'#10'begin'#10'  RunB;'#10'end;'#10'end.'#10);
    Fx.Put('src\uNbB.pas', 'unit uNbB;'#10'interface'#10'procedure RunB;'#10'implementation'#10'uses uNbC;'#10'procedure RunB;'#10'begin'#10'  RunC;'#10'end;'#10'end.'#10);
    Fx.Put('src\uNbC.pas', 'unit uNbC;'#10'interface'#10'procedure RunC;'#10'implementation'#10'procedure RunC;'#10'begin'#10'end;'#10'end.'#10);
    TT4s1.Idx(Fx, Fx.P('src'), '');
    Assert.IsTrue(TFile.Exists(Fx.Db), 'FATAL: index produced no DB');
    var R: TT4fRpcResult:= TT4fRpc.McpSession(TT3.Exe, Fx.Work, Fx.Db, [TT4s7.InitLine,
      TT4s7.CallLine(2, 'get_neighbors', '{"qname":"uNbB.RunB"}'),
      TT4s7.CallLine(3, 'get_neighbors', '{"qname":"uNbB.RunB","hops":2}'),
      TT4s7.CallLine(4, 'get_neighbors', '{"qname":"No.Such"}')], []);
    try
      var Ins: string:= TT4s1.Str(R.Response(1), 'result.instructions');
      FRec.Add('1 initialize carries instructions saying drag-lint first', TRegEx.IsMatch(Ins, 'drag-lint first', [roIgnoreCase]), 'got=' + Ins);
      var N1: TJSONValue:= TT4s7.ToolJson(R, 2, Keep);
      var N2: TJSONValue:= TT4s7.ToolJson(R, 3, Keep);  // dl:ok magic-literal@26c6 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      var N0: TJSONValue:= TT4s7.ToolJson(R, 4, Keep);  // dl:ok magic-literal@72c3 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
      var Q1: string:= Qnames(N1);
      FRec.Add('2a hop 1 holds the caller RunA and callee RunC', Q1.Contains(',uNbA.RunA,') and Q1.Contains(',uNbC.RunC,'), 'q1=' + Q1);
      var Seed: Integer:= 0;
      for var V: TJSONValue in TT4s1.Arr(N1, 'neighbors') do
        if (TT4s1.Str(V, 'qname') = 'uNbB.RunB') and (TT4s1.Str(V, 'hop') = '0') then
          Inc(Seed);
      FRec.Add('2b the seed is at hop 0', Seed = 1, 'seed rows=' + IntToStr(Seed));
      FRec.Add('2c omitted is stated (0)', TT4s1.Str(N1, 'omitted') = '0', 'omitted=' + TT4s1.Str(N1, 'omitted'));
      FRec.Add('2d unknown qname: empty neighbors', (N0 <> nil) and (Length(TT4s1.Arr(N0, 'neighbors')) = 0));
      FRec.Add('2e hops 2 is a superset of hops 1', Length(TT4s1.Arr(N2, 'neighbors')) >= Length(TT4s1.Arr(N1, 'neighbors')));
    finally
      R.Free;
    end;
    var J: TDLProcResult:= TT3.Go(Fx, ['graph', '--db', TT4fDb.Guard(Fx.Db), '--format', 'json']);
    var Jo: TJSONValue:= TJSONObject.ParseJSONValue(J.StdOut.Trim);
    if Jo <> nil then
      Keep.Add(Jo);
    var Edges: TArray<TJSONValue>:= TT4s1.Arr(Jo, 'edges');
    FRec.Add('3a graph --format json parses with edges', (Jo <> nil) and (Length(Edges) >= 2), 'raw=' + J.StdOut.Substring(0, 120));  // dl:ok large-magic-number@c85d, magic-literal@c85d -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    FRec.Add('3b json edge has from/to/weight', (Length(Edges) > 0) and (TT4s1.Str(Edges[0], 'from') <> '') and (TT4s1.Str(Edges[0], 'to') <> '') and (StrToIntDef(TT4s1.Str(Edges[0], 'weight'), 0) > 0));
    var H: string:= TT3.Go(Fx, ['graph', '--db', TT4fDb.Guard(Fx.Db), '--format', 'html']).StdOut;
    FRec.Add('3c graph --format html is a self-contained page', H.Contains('<!DOCTYPE html>') and H.Contains('application/json') and H.Contains('uNbA'));
    var Sv: TDLProcResult:= TT3.Go(Fx, ['graph', '--db', TT4fDb.Guard(Fx.Db), '--format', 'svg']);
    FRec.Add('3d unknown format still exits 2', Sv.ExitCode = 2, 'exit=' + IntToStr(Sv.ExitCode));
    var D: string:= TT3.Go(Fx, ['graph', '--db', TT4fDb.Guard(Fx.Db)]).StdOut;
    var Cli: string:= '';
    var Files: TArray<string>:= TDirectory.GetFiles(TDLPaths.Repo('src\cli'), 'DRagLint.CLI*.pas');
    TArray.Sort<string>(Files);
    for var F: string in Files do
      Cli:= Cli + TFile.ReadAllText(F, TEncoding.ANSI) + #13#10;
    var EdgeLine: string:= TRegEx.Match(Cli, '(?m)^.*"from":"%s","to":"%s","weight":%d.*$').Value;
    FRec.Add('3e json edges go through JsonEscape', EdgeLine.Contains('JsonEscape(FromUnit), JsonEscape(ToUnit)') and not TRegEx.IsMatch(Cli, 'function JsonEsc\('), 'line=' + EdgeLine);
    FRec.Add('CONTROL dot default starts with the generated comment and digraph', D.Contains('digraph DragLintDeps'));
  finally
    Fx.Free;
    Keep.Free;
  end;
end;

procedure TDLT4fs7NeighborsGraphExportTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs7NeighborsGraphExportTest.T1NeighborsGraphExportCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1NeighborsGraphExportCheck', ['1 initialize carries instructions saying drag-lint first',
    '2a hop 1 holds the caller RunA and callee RunC',
    '2b the seed is at hop 0',
    '2c omitted is stated (0)',
    '2d unknown qname: empty neighbors',
    '2e hops 2 is a superset of hops 1',
    '3a graph --format json parses with edges',
    '3b json edge has from/to/weight',
    '3c graph --format html is a self-contained page',
    '3d unknown format still exits 2',
    '3e json edges go through JsonEscape',
    'CONTROL dot default starts with the generated comment and digraph']);
  TDUnitX.RegisterTestFixture(TDLT4fs7NeighborsGraphExportTest);

end.