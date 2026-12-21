unit DRagLint.MCP.GraphTools;

{ The MCP graph tools (2.1 G05): god_nodes, get_community and graph_stats.

  Each answers from the same code as its command line twin and never writes: god_nodes cuts the god sections out of
  the `report --json` document, get_community picks one community out of the unit communities that `communities`
  prints, graph_stats counts both. Rows are bounded (GRAPH_TOOL_MAX_ROWS) and every answer states what the cap
  left out; a name that is in no community is an empty answer, not an error. }

interface

const
  /// <summary>Most rows (god nodes, or members of one community) a graph tool returns.</summary>
  GRAPH_TOOL_MAX_ROWS = 200;

/// <summary>The god_nodes answer: the god routines (or god units) of the project, as `report --json` lists them.</summary>
/// <param name="pDbPath">The project index; must exist.</param>
/// <param name="pLimit">Rows wanted; clamped to 1..GRAPH_TOOL_MAX_ROWS.</param>
/// <param name="pUnitLevel">True = the god units, False = the god routines.</param>
/// <returns>{"schema":"god-nodes/1","level":..,"threshold":..,"mean":..,"sd":..,"connected":..,"total":..,"omitted":..,
/// "rows":[{name,unit,path,line,fan_in,fan_out,degree,role}]}; omitted counts the rows the limit dropped.</returns>
/// <exception cref="Exception">Raised when the report cannot be built (no index); HandleToolsCall answers it as isError.</exception>
/// <remarks>Read-only.</remarks>
function GodNodesText(const pDbPath: string; pLimit: Integer; pUnitLevel: Boolean): string;

/// <summary>The get_community answer: the unit community that holds a unit or one of its routines.</summary>
/// <param name="pDbPath">The project index; must exist.</param>
/// <param name="pQName">A unit name, or a qualified routine or type name; the longest leading part that names an own
/// unit is used (case-insensitive).</param>
/// <returns>{"schema":"community/1","level":"unit","qname":..,"found":B,"communities":[..]}: one community with the
/// fields of `communities --json` (members capped at GRAPH_TOOL_MAX_ROWS, `omitted` says how many it cut), or an empty
/// list and found false when no community holds the name (or none was computed).</returns>
/// <remarks>Read-only. Not an error when the name is unknown.</remarks>
function GetCommunityText(const pDbPath, pQName: string): string;

/// <summary>The graph_stats answer: size of the project graph at a glance.</summary>
/// <param name="pDbPath">The project index; must exist.</param>
/// <returns>{"schema":"graph-stats/1","own_files","units","links","isolated","communities","routines","call_edges",
/// "god_nodes","god_units","god_node_threshold"}; the communities fields are 0 and `communities_note` says why when
/// they could not be computed.</returns>
/// <exception cref="Exception">Raised when the report cannot be built (no index).</exception>
/// <remarks>Read-only.</remarks>
function GraphStatsText(const pDbPath: string): string;

implementation

uses
  System.SysUtils
  , System.Math
  , System.JSON
  , DRagLint.Graph.Community  // dl:ok uses-global-census@bba2 -- REVIEWED 2026-12-21 G05: COMMUNITY_LEVEL_UNIT, the level name the community unit owns; nothing to move
  , DRagLint.CLI.Communities
  , DRagLint.Report.HealthStore
  ;

{ The parsed `report --json` document of an index, top rows per section. The caller frees it. }
function LoadReport(const pDbPath: string; pTop: Integer): TJSONObject;
begin
  var Text: string;
  var Error: string;
  if RunHealthReport(pDbPath, pTop, 'json', Text, Error) <> 0 then
    raise Exception.Create('report: ' + Error);  // dl:ok raise-bare-exception@86b7 -- HandleToolsCall's contract: every tool failure raises Exception and is mapped to an isError answer (GitHub #20)
  Result:= TJSONObject.ParseJSONValue(Text) as TJSONObject;
  if Result = nil then
    raise Exception.Create('report: the report is not JSON');  // dl:ok raise-bare-exception@5df2 -- HandleToolsCall's contract: every tool failure raises Exception and is mapped to an isError answer (GitHub #20)
end;

function IntOf(const pDoc: TJSONObject; const pPath: string): Integer;
begin
  var V: TJSONValue:= pDoc.FindValue(pPath);
  Result:= if V = nil then 0 else StrToIntDef(V.Value, 0);
end;

function GodNodesText(const pDbPath: string; pLimit: Integer; pUnitLevel: Boolean): string;
begin
  var Rep: TJSONObject:= LoadReport(pDbPath, Min(Max(pLimit, 1), GRAPH_TOOL_MAX_ROWS));
  try
    var Section: TJSONObject:= Rep.FindValue(if pUnitLevel then 'god_units' else 'god_nodes') as TJSONObject;
    var Root: TJSONObject:= TJSONObject.Create;
    try
      Root.AddPair('schema', 'god-nodes/1');
      Root.AddPair('level', if pUnitLevel then 'unit' else 'routine');
      if Section <> nil then
        for var P: TJSONPair in Section do
          Root.AddPair(P.JsonString.Value, P.JsonValue.Clone as TJSONValue);
      Result:= Root.ToJSON;
    finally
      Root.Free;
    end;
  finally
    Rep.Free;
  end;
end;

function GetCommunityText(const pDbPath, pQName: string): string;
begin
  var Res: TCommunityResult:= ReportCommunities(pDbPath);
  var Found:= -1;
  var Matched:= '';
  var Cand:= pQName;
  while (Found < 0) and (Cand <> '') and Res.Computed do
  begin
    for var C:= 0 to High(Res.Communities) do
      for var M in Res.Communities[C].Members do
        if SameText(M, Cand) then
        begin
          Found:= C;
          Matched:= M;
          Break;
        end;
    var Dot:= Cand.LastIndexOf('.');
    Cand:= if (Found >= 0) or (Dot < 1) then '' else Cand.Substring(0, Dot);
  end;
  var Root: TJSONObject:= TJSONObject.Create;
  try
    Root.AddPair('schema', 'community/1');
    Root.AddPair('level', COMMUNITY_LEVEL_UNIT);
    Root.AddPair('qname', pQName);
    Root.AddPair('found', TJSONBool.Create(Found >= 0));
    if Found >= 0 then
    begin
      Root.AddPair('matched', Matched);
      var One:= Res;
      One.Communities:= [Res.Communities[Found]];
      Root.AddPair('communities', CommunitiesToJsonArray(One, 0, GRAPH_TOOL_MAX_ROWS));
    end
    else
    begin
      if (not Res.Computed) and (Res.Note <> '') then Root.AddPair('note', Res.Note);
      Root.AddPair('communities', TJSONArray.Create);
    end;
    Result:= Root.ToJSON;
  finally
    Root.Free;
  end;
end;

function GraphStatsText(const pDbPath: string): string;
begin
  var Comm: TCommunityResult:= ReportCommunities(pDbPath);
  var Rep: TJSONObject:= LoadReport(pDbPath, 1);
  try
    var Root: TJSONObject:= TJSONObject.Create;
    try
      Root.AddPair('schema', 'graph-stats/1');
      Root.AddPair('own_files', TJSONNumber.Create(IntOf(Rep, 'scope.own_files')));
      Root.AddPair('units', TJSONNumber.Create(Comm.Nodes));
      Root.AddPair('links', TJSONNumber.Create(Comm.Links));
      Root.AddPair('isolated', TJSONNumber.Create(Comm.Isolated));
      Root.AddPair('communities', TJSONNumber.Create(Length(Comm.Communities)));
      if (not Comm.Computed) and (Comm.Note <> '') then Root.AddPair('communities_note', Comm.Note);
      Root.AddPair('routines', TJSONNumber.Create(IntOf(Rep, 'scope.routines')));
      Root.AddPair('call_edges', TJSONNumber.Create(IntOf(Rep, 'scope.edges')));
      Root.AddPair('god_nodes', TJSONNumber.Create(IntOf(Rep, 'god_nodes.total')));
      Root.AddPair('god_units', TJSONNumber.Create(IntOf(Rep, 'god_units.total')));
      Root.AddPair('god_node_threshold', TJSONNumber.Create(IntOf(Rep, 'god_nodes.threshold')));
      Result:= Root.ToJSON;
    finally
      Root.Free;
    end;
  finally
    Rep.Free;
  end;
end;

end.
