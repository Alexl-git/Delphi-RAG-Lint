unit DLT.V210g05.GraphTools;

/// <summary>2.1 G05: the MCP tools god_nodes, get_community and graph_stats, through a real `serve` session.</summary>
/// <remarks>The project: twelve units (U01..U12) that each use the unit God and call its routine GodP (so GodP has twelve
/// callers: a god routine), and a separate pair X1 uses X2 where X1.PX1 calls X2.PX2. Each tool must give the answer of
/// its command line twin: god_nodes the god rows of `report --json`, get_community the members of `communities --json`,
/// graph_stats the counts of both. Bounded at 200 rows with `omitted`; an unknown name is an empty list, not an error.
/// Category v210g05.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4f.Common;

type
  /// <summary>One scratch project and one MCP session over it.</summary>
  [TestFixture]
  [Category('v210g05')]
  TDLV210G05Test = class
  strict private
    FDir : string;
    FDb  : string;
    FSess: TT4fRpcResult;
    FReport: string;
    FComms : string;
    class function Text(pR: TT4fRpcResult; pId: Integer): string; static;
    function Cli(const pArgs: array of string): string;
  public
    /// <summary>Indexes the project and runs the session.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>tools/list names the three tools; get_community requires qname; all take db.</summary>
    [Test] procedure ToolsList_NamesTheThreeTools;
    /// <summary>god_nodes returns the rows of `report --json` god_nodes; the control: the list is not empty and names GodP.</summary>
    [Test] procedure GodNodes_EqualsReport;
    /// <summary>limit 1 returns one row and says how many it left out; the default carries an omitted field.</summary>
    [Test] procedure GodNodes_IsBounded;
    /// <summary>god_nodes with level unit returns the god_units rows of the report.</summary>
    [Test] procedure GodNodes_UnitLevel;
    /// <summary>get_community of X1 returns the members `communities --json` gives for the community of X1.</summary>
    [Test] procedure GetCommunity_SameMembersAsVerb;
    /// <summary>A routine name answers with the community of its unit.</summary>
    [Test] procedure GetCommunity_RoutineName_UsesItsUnit;
    /// <summary>An unknown name is found false with an empty list, not an error.</summary>
    [Test] procedure GetCommunity_Unknown_IsEmptyNotError;
    /// <summary>A call without qname is refused with -32602 and the server keeps serving.</summary>
    [Test] procedure GetCommunity_MissingQname_IsRefused;
    /// <summary>graph_stats agrees with `communities --json` and `report --json` on every count.</summary>
    [Test] procedure GraphStats_AgreesWithTheVerbs;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  SERVE_MS = 180000;
  CLI_MS   = 60000;
  INVALID_PARAMS = -32602;
  CALLERS = 12;
  SHOW_CHARS = 200; { how much of a document a failure message quotes }

  R_INIT = 1;
  R_LIST = 2;
  R_GODS = 3;
  R_GODS_ONE = 4;
  R_GODS_UNIT = 5;
  R_COMM = 6;
  R_COMM_ROUTINE = 7;
  R_COMM_UNKNOWN = 8;
  R_COMM_MISSING = 9;
  R_STATS = 10;
  R_AFTER = 11;

function Msg(pId: Integer; const pMethod, pParams: string): string;
begin
  Result:= Format('{"jsonrpc":"2.0","id":%d,"method":"%s","params":%s}', [pId, pMethod, pParams]);
end;

function Call(pId: Integer; const pTool, pArgs: string): string;
begin
  Result:= Msg(pId, 'tools/call', '{"name":"' + pTool + '","arguments":' + pArgs + '}');
end;

function Canon(const pJson: string): string;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Result:= if V = nil then '<not json: ' + Copy(pJson, 1, SHOW_CHARS) + '>' else V.ToJSON;
  finally
    V.Free;
  end;
end;

{ the ToJSON of the value at a path of a document, or '<missing path>' }
function Pick(const pJson, pPath: string): string;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    var P: TJSONValue:= if V = nil then nil else V.FindValue(pPath);
    Result:= if P = nil then '<missing ' + pPath + ' in ' + Copy(pJson, 1, SHOW_CHARS) + '>' else P.ToJSON;
  finally
    V.Free;
  end;
end;

{ the number of elements of the array at a path of a document, as text; '<missing ..>' when it is no array }
function CountOf(const pJson, pPath: string): string;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    var P: TJSONValue:= if V = nil then nil else V.FindValue(pPath);
    Result:= if P is TJSONArray then IntToStr(TJSONArray(P).Count) else '<missing array ' + pPath + ' in ' + Copy(pJson, 1, SHOW_CHARS) + '>';
  finally
    V.Free;
  end;
end;

{ the members array of the community of the verb's document that holds pName }
function MembersOfCommunity(const pJson, pName: string): string;
begin
  Result:= '<no community holds ' + pName + '>';
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    if V = nil then Exit('<not json>');
    for var C: TJSONValue in V.GetValue<TJSONArray>('communities') do
      for var M: TJSONValue in C.GetValue<TJSONArray>('members') do
        if SameText(M.Value, pName) then Exit(C.GetValue<TJSONArray>('members').ToJSON);
  finally
    V.Free;
  end;
end;

class function TDLV210G05Test.Text(pR: TT4fRpcResult; pId: Integer): string;
begin
  Result:= '';
  var Res: TJSONValue:= pR.ResultOf(pId);
  if Res is not TJSONObject then Exit('<no result: ' + (if pR.ErrorOf(pId) = nil then 'no reply' else pR.ErrorOf(pId).ToJSON) + '>');
  var C: TJSONArray:= TJSONObject(Res).GetValue<TJSONArray>('content', nil);
  if (C <> nil) and (C.Count > 0) then Result:= C.Items[0].GetValue<string>('text', '');
end;

function TDLV210G05Test.Cli(const pArgs: array of string): string;
var
  A: TArray<string>;
begin
  A:= nil;
  for var S: string in pArgs do A:= A + [S];
  var Run: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, A + ['--db', FDb, '--output-encoding', 'utf8'], FDir, CLI_MS);
  Result:= Run.StdOut;
end;

procedure TDLV210G05Test.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v210g05');
  FDb:= TPath.Combine(FDir, 'gapp.sqlite');
  var Listed: string:= '  God in ''God.pas'',' + #13#10 + '  X1 in ''X1.pas'',' + #13#10 + '  X2 in ''X2.pas''';
  var Refs: string:= '    <DCCReference Include="God.pas"/>'#13#10'    <DCCReference Include="X1.pas"/>'#13#10 +
    '    <DCCReference Include="X2.pas"/>'#13#10;
  TFile.WriteAllText(TPath.Combine(FDir, 'God.pas'), 'unit God;'#13#10'interface'#13#10'procedure GodP;'#13#10'implementation'#13#10 +
    'procedure GodP;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FDir, 'X2.pas'), 'unit X2;'#13#10'interface'#13#10'procedure PX2;'#13#10'implementation'#13#10 +
    'procedure PX2;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FDir, 'X1.pas'), 'unit X1;'#13#10'interface'#13#10'procedure PX1;'#13#10'implementation'#13#10 +
    'uses X2;'#13#10'procedure PX1;'#13#10'begin'#13#10'  PX2;'#13#10'end;'#13#10'end.'#13#10, TEncoding.ASCII);
  for var I: Integer:= 1 to CALLERS do
  begin
    var N: string:= Format('U%.2d', [I]);
    TFile.WriteAllText(TPath.Combine(FDir, N + '.pas'), 'unit ' + N + ';'#13#10'interface'#13#10'procedure P' + N + ';'#13#10 +
      'implementation'#13#10'uses God;'#13#10'procedure P' + N + ';'#13#10'begin'#13#10'  GodP;'#13#10'end;'#13#10'end.'#13#10, TEncoding.ASCII);
    Listed:= Listed + ','#13#10'  ' + N + ' in ''' + N + '.pas''';
    Refs:= Refs + '    <DCCReference Include="' + N + '.pas"/>'#13#10;
  end;
  TFile.WriteAllText(TPath.Combine(FDir, 'gapp.dpr'), 'program gapp;'#13#10'uses'#13#10 + Listed + ';'#13#10'begin'#13#10'end.'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FDir, 'gapp.dproj'),
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10'  <PropertyGroup>'#13#10 +
    '    <MainSource>gapp.dpr</MainSource>'#13#10'  </PropertyGroup>'#13#10'  <ItemGroup>'#13#10 +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    Refs + '  </ItemGroup>'#13#10'</Project>'#13#10, TEncoding.ASCII);
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe,
    ['index', '--project', TPath.Combine(FDir, 'gapp.dproj'), '--db', FDb, '--library-db', 'none'], FDir, SERVE_MS);
  Assert.AreEqual(0, R.ExitCode, 'FATAL: index: ' + R.StdOut + R.StdErr);

  FReport:= Cli(['report', '--json', '--limit', '200']);
  FComms := Cli(['communities', '--json']);
  FSess:= TT4fRpc.McpSession(TDLPaths.EngineExe, FDir, FDb, [
    Msg(R_INIT, 'initialize', '{}'),
    Msg(R_LIST, 'tools/list', '{}'),
    Call(R_GODS, 'god_nodes', '{}'),
    Call(R_GODS_ONE, 'god_nodes', '{"limit":1}'),
    Call(R_GODS_UNIT, 'god_nodes', '{"level":"unit"}'),
    Call(R_COMM, 'get_community', '{"qname":"X1"}'),
    Call(R_COMM_ROUTINE, 'get_community', '{"qname":"X1.PX1"}'),
    Call(R_COMM_UNKNOWN, 'get_community', '{"qname":"NoSuch.Thing"}'),
    Call(R_COMM_MISSING, 'get_community', '{}'),
    Call(R_STATS, 'graph_stats', '{}'),
    Call(R_AFTER, 'god_nodes', '{"limit":1}')], [], SERVE_MS);
end;

procedure TDLV210G05Test.TearDownFixture;
begin
  FSess.Free;
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV210G05Test.ToolsList_NamesTheThreeTools;
begin
  var Res: TJSONValue:= FSess.ResultOf(R_LIST);
  Assert.IsNotNull(Res, 'tools/list answers');
  for var Name: string in ['god_nodes', 'get_community', 'graph_stats'] do
  begin
    var Schema: TJSONObject:= nil;
    for var T: TJSONValue in Res.GetValue<TJSONArray>('tools') do
      if T.GetValue<string>('name', '') = Name then Schema:= T.GetValue<TJSONObject>('inputSchema');
    Assert.IsNotNull(Schema, Name + ' is offered');
    Assert.IsNotNull(Schema.FindValue('properties.db'), Name + ' takes db');
    if Name = 'get_community' then
      Assert.IsTrue(Schema.GetValue<TJSONArray>('required').ToJSON.Contains('qname'), 'get_community requires qname');
  end;
  Assert.IsNotNull(Res.FindValue('tools'), 'positive control: the list is the real tools list');
end;

procedure TDLV210G05Test.GodNodes_EqualsReport;
begin
  var Want: string:= Pick(FReport, 'god_nodes.rows');
  Assert.IsTrue(Want.Contains('GodP'), 'control: the report names GodP as a god node: ' + Want);
  Assert.AreEqual(Want, Pick(Text(FSess, R_GODS), 'rows'), 'the tool returns the god rows of report --json');
  Assert.AreEqual(Pick(FReport, 'god_nodes.threshold'), Pick(Text(FSess, R_GODS), 'threshold'));
end;

procedure TDLV210G05Test.GodNodes_IsBounded;
begin
  var One: string:= Text(FSess, R_GODS_ONE);
  Assert.AreEqual('1', CountOf(One, 'rows'), 'limit 1 keeps one row: ' + One);
  var Total: Integer:= StrToIntDef(Pick(FReport, 'god_nodes.total'), -1);
  Assert.IsTrue(Total >= 1, 'control: the report has a god node');
  Assert.AreEqual(IntToStr(Total - 1), Pick(One, 'omitted'), 'omitted says what the cap dropped');
  Assert.IsFalse(Pick(Text(FSess, R_GODS), 'omitted').StartsWith('<missing'), 'the default answer states omitted too');
  Assert.IsTrue(FSess.ResultOf(R_AFTER) <> nil, 'the server kept serving');
end;

procedure TDLV210G05Test.GodNodes_UnitLevel;
begin
  Assert.AreEqual(Pick(FReport, 'god_units.rows'), Pick(Text(FSess, R_GODS_UNIT), 'rows'));
  Assert.AreEqual('"unit"', Pick(Text(FSess, R_GODS_UNIT), 'level'));
end;

procedure TDLV210G05Test.GetCommunity_SameMembersAsVerb;
begin
  var Want: string:= MembersOfCommunity(FComms, 'X1');
  Assert.IsTrue(Want.Contains('X2'), 'control: the verb puts X1 and X2 together: ' + Want);
  var Got: string:= Text(FSess, R_COMM);
  Assert.AreEqual('true', Pick(Got, 'found'), Got);
  Assert.AreEqual('1', CountOf(Got, 'communities'), Got);
  Assert.AreEqual(Want, Pick(Got, 'communities[0].members'), 'the same members as communities --json');
  Assert.AreNotEqual(Want, MembersOfCommunity(FComms, 'God'), 'control: God is in another community');
end;

procedure TDLV210G05Test.GetCommunity_RoutineName_UsesItsUnit;
begin
  Assert.AreEqual('true', Pick(Text(FSess, R_COMM_ROUTINE), 'found'), Text(FSess, R_COMM_ROUTINE));
  Assert.AreEqual(Pick(Text(FSess, R_COMM), 'communities[0].members'), Pick(Text(FSess, R_COMM_ROUTINE), 'communities[0].members'),
    Text(FSess, R_COMM_ROUTINE));
end;

procedure TDLV210G05Test.GetCommunity_Unknown_IsEmptyNotError;
begin
  Assert.IsNull(FSess.ErrorOf(R_COMM_UNKNOWN), 'no error');
  var Got: string:= Text(FSess, R_COMM_UNKNOWN);
  Assert.AreEqual('false', Pick(Got, 'found'), Got);
  Assert.AreEqual('0', CountOf(Got, 'communities'), Got);
end;

procedure TDLV210G05Test.GetCommunity_MissingQname_IsRefused;
begin
  var E: TJSONObject:= FSess.ErrorOf(R_COMM_MISSING);
  Assert.IsNotNull(E, 'the call is refused');
  Assert.AreEqual(INVALID_PARAMS, E.GetValue<Integer>('code', 0), E.ToJSON);
  Assert.IsTrue(FSess.ResultOf(R_STATS) <> nil, 'the server kept serving');
end;

procedure TDLV210G05Test.GraphStats_AgreesWithTheVerbs;
begin
  var S: string:= Text(FSess, R_STATS);
  Assert.AreEqual(Pick(FComms, 'nodes'), Pick(S, 'units'), S);
  Assert.AreEqual(Pick(FComms, 'links'), Pick(S, 'links'), S);
  Assert.AreEqual(Pick(FComms, 'isolated'), Pick(S, 'isolated'), S);
  Assert.AreEqual(CountOf(FComms, 'communities'), Pick(S, 'communities'), S);
  Assert.AreEqual(Pick(FReport, 'scope.routines'), Pick(S, 'routines'), S);
  Assert.AreEqual(Pick(FReport, 'scope.edges'), Pick(S, 'call_edges'), S);
  Assert.AreEqual(Pick(FReport, 'god_nodes.total'), Pick(S, 'god_nodes'), S);
  Assert.AreEqual(Pick(FReport, 'god_units.total'), Pick(S, 'god_units'), S);
  Assert.AreNotEqual('0', Pick(S, 'units'), 'control: the project has units');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210G05Test);

end.
