unit DRagLint.Graph.Community;

{ drag-lint 2.1 -- communities of a weighted graph by the Louvain method. Shared by Project Explorer (the areas of a large
  folder, DRagLint.Explorer.Areas), the `communities` verb (DRagLint.CLI.Communities) and the communities section of
  `report` (DRagLint.Report.Health).

  Pure: no database, no files. Weights are integers, the resolution is an integer in thousandths, nodes are visited in a
  fixed order and every tie goes to the lower number, so the same graph gives the same groups on every run.
  FindCommunities also puts the nodes in the order of their keys before it numbers them, so the order in which a caller
  (or the index under it) lists them does not change the result. }

interface

uses
  System.SysUtils, System.JSON, System.Generics.Collections;

const
  /// <summary>Resolution 1.0 (classic modularity), in thousandths: the unit of every resolution in this unit.</summary>
  COMMUNITY_RESOLUTION_ONE = 1000;
  /// <summary>Members a community shows when no cap is given.</summary>
  COMMUNITY_DEFAULT_MEMBERS = 20;
  /// <summary>Schema id of the JSON document of the communities verb.</summary>
  COMMUNITY_SCHEMA = 'communities/1';
  /// <summary>Level name: one node per own unit.</summary>
  COMMUNITY_LEVEL_UNIT = 'unit';
  /// <summary>Level name: one node per own routine.</summary>
  COMMUNITY_LEVEL_ROUTINE = 'routine';
  /// <summary>The heaviest link (both directions added up) that still counts as a bridge between two communities: 2 = a
  /// uses entry with no certain call.</summary>
  COMMUNITY_BRIDGE_MAX_WEIGHT = 2;
  /// <summary>The resolution steps of the stability score, as factors of the resolution in thousandths (0.75, 0.9, 1.1,
  /// 1.25 times).</summary>
  COMMUNITY_STABILITY_STEPS: array[0..3] of Integer = (750, 900, 1100, 1250);

type
  /// <summary>How the groups are found.</summary>
  /// <remarks>caLouvain = the Louvain method (Project Explorer's, and the default). caLeiden = Louvain moves plus the Leiden
  /// refinement (Traag, Waltman, van Eck 2019): no community is ever disconnected.</remarks>
  TCommunityAlgorithm = (caLouvain, caLeiden);

const
  /// <summary>The names of the algorithms on the command line and in the output.</summary>
  COMMUNITY_ALGORITHM_NAMES: array[TCommunityAlgorithm] of string = ('louvain', 'leiden');

type
  /// <summary>A neighbour of a node: its number and the weight of the link.</summary>
  TCommunityNeighbour = TPair<Integer, Int64>;

  /// <summary>An undirected weighted graph, nodes numbered from 0; each link stands at both ends.</summary>
  TCommunityGraph = record
    /// <summary>The neighbours of each node, ordered by number.</summary>
    Next: TArray<TArray<TCommunityNeighbour>>;
    /// <summary>Twice the weight inside a merged node; 0 for a node of the input.</summary>
    Loops: TArray<Int64>;
  end;

  /// <summary>One node a caller hands to FindCommunities.</summary>
  TCommunityNode = record
    /// <summary>Unique sort key: the path below the root for a unit, path + routine + line for a routine.</summary>
    Key: string;
    /// <summary>The name a member is shown by: the unit name, or Unit.Routine.</summary>
    Name: string;
    /// <summary>The unit of the node (the node itself at unit level): names a community.</summary>
    UnitName: string;
    /// <summary>Its folder below the root, '/' separated; '.' = the root.</summary>
    Folder: string;
  end;

  /// <summary>One directed link a caller hands to FindCommunities; both directions of a pair add up.</summary>
  TCommunityEdge = record
    /// <summary>Position of the using or calling node in the node list.</summary>
    FromNode: Integer;
    /// <summary>Position of the used or called node in the node list.</summary>
    ToNode: Integer;
    /// <summary>Weight; above 0.</summary>
    Weight: Int64;
  end;

  /// <summary>One community of a result.</summary>
  TCommunity = record
    /// <summary>Its number: 0 for the largest; equal sizes by their first node in key order.</summary>
    Id: Integer;
    /// <summary>Members.</summary>
    Size: Integer;
    /// <summary>The weight of the links between two members.</summary>
    Inside: Int64;
    /// <summary>The weight of the links from a member to a node of another community.</summary>
    Outside: Int64;
    /// <summary>The unit of the most used member and the folder all members share: 'Unit (folder)'.</summary>
    Caption: string;
    /// <summary>The folder all members share; '.' = none below the root.</summary>
    Folder: string;
    /// <summary>All member names: most used first (distinct members of the graph, hubs left out, with a link to it), then
    /// in key order.</summary>
    Members: TArray<string>;
    /// <summary>With the quality figures only: how well the community survives a change of the resolution, 0..1 -- the
    /// mean over COMMUNITY_STABILITY_STEPS of its best Jaccard overlap with a community found at that step.</summary>
    Stability: Double;
  end;

  /// <summary>The only link between two communities.</summary>
  TCommunityBridge = record
    /// <summary>The name of the node that comes first in key order.</summary>
    FromName: string;
    /// <summary>The name of the other node.</summary>
    ToName: string;
    /// <summary>The key (path below the root) of the first node.</summary>
    FromPath: string;
    /// <summary>Id of the community of the first node.</summary>
    FromCommunity: Integer;
    /// <summary>Id of the community of the other node.</summary>
    ToCommunity: Integer;
    /// <summary>The weight of the link, both directions added up.</summary>
    Weight: Int64;
  end;

  /// <summary>The communities of one graph.</summary>
  TCommunityResult = record
    /// <summary>False = not computed (Note says why); the report then leaves its section out.</summary>
    Computed: Boolean;
    /// <summary>Why the result was not computed; '' when it was.</summary>
    Note: string;
    /// <summary>COMMUNITY_LEVEL_UNIT or COMMUNITY_LEVEL_ROUTINE.</summary>
    Level: string;
    /// <summary>Resolution in thousandths.</summary>
    Resolution: Integer;
    /// <summary>Nodes handed in, hubs included.</summary>
    Nodes: Integer;
    /// <summary>Linked node pairs in the graph (without hubs).</summary>
    Links: Integer;
    /// <summary>Nodes with no link (hubs not counted): in no community.</summary>
    Isolated: Integer;
    /// <summary>Names of the hubs left out, in key order; empty without --exclude-hubs.</summary>
    Hubs: TArray<string>;
    /// <summary>The communities by Id.</summary>
    Communities: TArray<TCommunity>;
    /// <summary>Names of the nodes counted in Isolated, in key order.</summary>
    IsolatedNames: TArray<string>;
    /// <summary>Every pair of communities with exactly one link between them, that link no heavier than
    /// COMMUNITY_BRIDGE_MAX_WEIGHT: by the two community ids, then key order.</summary>
    Bridges: TArray<TCommunityBridge>;
    /// <summary>The algorithm that found them.</summary>
    Algorithm: TCommunityAlgorithm;
    /// <summary>True = the quality figures below were computed (--stability).</summary>
    Quality: Boolean;
    /// <summary>Modularity of the groups at the resolution, on the graph without hubs.</summary>
    Modularity: Double;
    /// <summary>Communities whose members are not all linked through members: always 0 for Leiden.</summary>
    Disconnected: Integer;
    /// <summary>The stability of the communities weighted by size, 0..1.</summary>
    Stability: Double;
    /// <summary>The resolutions (thousandths) the stability compared with: COMMUNITY_STABILITY_STEPS applied.</summary>
    StabilityResolutions: TArray<Integer>;
  end;

/// <summary>The weight of the links between two units, as Project Explorer counts them.</summary>
/// <param name="pUsesCount">Uses entries in this direction.</param>
/// <param name="pCalls">Certain calls in this direction.</param>
/// <returns>2 when there is a uses entry, plus floor(log2(calls)) + 1 for the calls, at most 8 for them.</returns>
function CommunityLinkWeight(pUsesCount, pCalls: Integer): Integer;

/// <summary>Whether a node is a hub: linked to more than a fifth of the nodes (Project Explorer's rule).</summary>
/// <param name="pLinked">Distinct nodes it is linked to, in either direction.</param>
/// <param name="pNodes">All nodes.</param>
/// <returns>True when pLinked * 100 &gt; pNodes * 20.</returns>
function IsCommunityHub(pLinked, pNodes: Integer): Boolean;

/// <summary>A sum of weights by neighbour, as a list ordered by number.</summary>
/// <param name="pSums">Weight by neighbour number; read only.</param>
/// <returns>The pairs, lowest number first.</returns>
function SortedCommunityNeighbours(const pSums: TDictionary<Integer, Int64>): TArray<TCommunityNeighbour>;

/// <summary>The Louvain method: the group of every node.</summary>
/// <param name="pGraph">The graph; links stand at both ends, neighbours ordered by number.</param>
/// <param name="pGroups">Out: the number of groups.</param>
/// <param name="pResolution">Resolution in thousandths; COMMUNITY_RESOLUTION_ONE = classic modularity. Higher = smaller
/// groups.</param>
/// <returns>The group of each node, numbered by the first node of each group.</returns>
/// <remarks>Each pass moves every node, lowest number first, to the neighbour group of the largest gain (2m k_in - r
/// Sigma_tot k, all in integers) until nothing moves or 50 rounds ran; then each group becomes one node and the pass runs
/// again until the number of groups stays. Ties go to the lower group number.</remarks>
function LouvainCommunities(const pGraph: TCommunityGraph; out pGroups: Integer;
  pResolution: Integer = COMMUNITY_RESOLUTION_ONE): TArray<Integer>;

/// <summary>The Leiden method: the group of every node; no group is disconnected.</summary>
/// <param name="pGraph">The graph; links stand at both ends, neighbours ordered by number.</param>
/// <param name="pGroups">Out: the number of groups.</param>
/// <param name="pResolution">Resolution in thousandths, as LouvainCommunities.</param>
/// <returns>The group of each node, numbered by the first node of each group.</returns>
/// <remarks>Each level: the Louvain moves (as LouvainCommunities), then the refinement -- inside each group every node
/// starts alone, and a node still alone that is well connected to its group (links to the rest of it &gt;= r k_v (K_C -
/// k_v) / 2m) joins the well-connected subgroup of the largest positive gain; ties to the lower number. The aggregate
/// graph has one node per subgroup and starts from the groups of the moves. It stops when the moves leave every node
/// alone, the refinement merges nothing, or 50 levels ran; a group whose members are not all linked is then split into
/// its linked parts. No random choice: the same graph gives the same groups on every run.</remarks>
function LeidenCommunities(const pGraph: TCommunityGraph; out pGroups: Integer;  // dl:ok unused-public-symbol@9b17 -- REVIEWED 2026-12-21 G13: public so the DLTester white-box tests (DLT.V220g13.Leiden) can call it; the index covers drag-lint.dproj only, not the test project
  pResolution: Integer = COMMUNITY_RESOLUTION_ONE): TArray<Integer>;

/// <summary>Counts the groups whose members are not all linked through members of the same group.</summary>
/// <param name="pGraph">The graph.</param>
/// <param name="pGroup">The group of each node.</param>
/// <returns>The number of such groups; 0 when every group is connected.</returns>
function DisconnectedCommunities(const pGraph: TCommunityGraph; const pGroup: TArray<Integer>): Integer;  // dl:ok unused-public-symbol@8cb6 -- REVIEWED 2026-12-21 G13: public so the DLTester white-box tests (DLT.V220g13.Leiden) can call it; the index covers drag-lint.dproj only, not the test project

/// <summary>The modularity of a grouping: Sum over groups of in_c / 2m - r (tot_c / 2m)^2.</summary>
/// <param name="pGraph">The graph.</param>
/// <param name="pGroup">The group of each node.</param>
/// <param name="pResolution">Resolution in thousandths.</param>
/// <returns>The modularity; 0 for a graph without links.</returns>
function CommunityModularity(const pGraph: TCommunityGraph; const pGroup: TArray<Integer>;  // dl:ok unused-public-symbol@8381 -- REVIEWED 2026-12-21 G13: public so the DLTester white-box tests (DLT.V220g13.Leiden) can call it; the index covers drag-lint.dproj only, not the test project
  pResolution: Integer = COMMUNITY_RESOLUTION_ONE): Double;

/// <summary>Reads an algorithm name, case-blind.</summary>
/// <param name="pText">'louvain' or 'leiden'.</param>
/// <param name="pAlgorithm">Out: the algorithm; caLouvain when the name is unknown.</param>
/// <returns>False for an unknown name.</returns>
function TryCommunityAlgorithm(const pText: string; out pAlgorithm: TCommunityAlgorithm): Boolean;

/// <summary>The communities of the nodes and links a caller loaded.</summary>
/// <param name="pNodes">The nodes; keys unique.</param>
/// <param name="pEdges">The links between them; a self-link is ignored.</param>
/// <param name="pLevel">The level name the result carries.</param>
/// <param name="pResolution">Resolution in thousandths, at least 1.</param>
/// <param name="pExcludeHubs">True leaves out the hubs (IsCommunityHub over all nodes) before the groups are found.</param>
/// <param name="pAlgorithm">The method that finds the groups.</param>
/// <param name="pQuality">True also computes the quality figures: modularity, disconnected communities and the stability
/// score (the same method run again at each of COMMUNITY_STABILITY_STEPS).</param>
/// <returns>A computed result. A node without a link is in no community; it is counted in Isolated.</returns>
/// <remarks>Independent of the order of pNodes and pEdges: the nodes are numbered in key order first. With the defaults
/// the result is the 2.1 result, field for field.</remarks>
function FindCommunities(const pNodes: TArray<TCommunityNode>; const pEdges: TArray<TCommunityEdge>;
  const pLevel: string; pResolution: Integer; pExcludeHubs: Boolean; pAlgorithm: TCommunityAlgorithm = caLouvain;
  pQuality: Boolean = False): TCommunityResult;

/// <summary>Reads a resolution: a positive decimal number with a dot, at most three decimals used.</summary>
/// <param name="pText">The text, e.g. '1', '0.5', '1.25'.</param>
/// <param name="pResolution">Out: the resolution in thousandths.</param>
/// <returns>False when the text is no number or rounds to 0 thousandths or less.</returns>
function TryCommunityResolution(const pText: string; out pResolution: Integer): Boolean;

/// <summary>Appends the communities as text: a header line, one line per community, its members below it.</summary>
/// <param name="pSb">Receives the lines (CRLF).</param>
/// <param name="pResult">A computed result.</param>
/// <param name="pCommunityCap">Communities shown; below 1 = all. A cut list says how many it omitted.</param>
/// <param name="pMemberCap">Members shown per community; below 1 = COMMUNITY_DEFAULT_MEMBERS.</param>
procedure AppendCommunitiesText(const pSb: TStringBuilder; const pResult: TCommunityResult;
  pCommunityCap, pMemberCap: Integer);

/// <summary>The communities as a JSON array.</summary>
/// <param name="pResult">A computed result.</param>
/// <param name="pCommunityCap">Communities in the array; below 1 = all.</param>
/// <param name="pMemberCap">Members per community; below 1 = COMMUNITY_DEFAULT_MEMBERS.</param>
/// <returns>A new array the caller owns: [{id, size, cohesion, inside, outside, label, folder, omitted, members[]}].</returns>
function CommunitiesToJsonArray(const pResult: TCommunityResult; pCommunityCap, pMemberCap: Integer): TJSONArray;

/// <summary>The JSON document of the communities verb (schema communities/1).</summary>
/// <param name="pResult">A computed result.</param>
/// <param name="pMemberCap">Members per community; below 1 = COMMUNITY_DEFAULT_MEMBERS.</param>
/// <returns>{schema, level, resolution, nodes, links, isolated, hubs_excluded[], communities[]} on one line.</returns>
function CommunitiesToJson(const pResult: TCommunityResult; pMemberCap: Integer): string;

implementation

uses
  System.Math, System.Generics.Defaults;

const
  USES_WEIGHT = 2;
  CALLS_MOST = 8;          { most that the calls of one direction add to a weight }
  MAX_ROUNDS = 50;
  HUB_PERCENT = 20;        { a node linked to more of the nodes is a hub }
  PERCENT = 100;
  ROOT_FOLDER = '.';
  COHESION_DECIMALS = -2;
  MODULARITY_DECIMALS = -3;
  THOUSANDTHS_DIGITS = 3;

function CommunityLinkWeight(pUsesCount, pCalls: Integer): Integer;
begin
  Result:= if pUsesCount > 0 then USES_WEIGHT else 0;
  if pCalls = 0 then
    Exit;
  var Bits:= 0; { floor(log2(calls)) + 1 }
  var Calls:= pCalls;
  while (Calls > 0) and (Bits < CALLS_MOST) do
  begin
    Inc(Bits);
    Calls:= Calls shr 1;
  end;
  Inc(Result, Bits);
end;

function IsCommunityHub(pLinked, pNodes: Integer): Boolean;
begin
  Result:= Int64(pLinked) * PERCENT > Int64(pNodes) * HUB_PERCENT;
end;

function SortedCommunityNeighbours(const pSums: TDictionary<Integer, Int64>): TArray<TCommunityNeighbour>;
begin
  Result:= pSums.ToArray;
  TArray.Sort<TCommunityNeighbour>(Result, TComparer<TCommunityNeighbour>.Construct(
    function(const pLeft, pRight: TCommunityNeighbour): Integer
    begin
      Result:= pLeft.Key - pRight.Key;
    end));
end;

{ the weight of the links of every node, its loops included }
function Degrees(const pGraph: TCommunityGraph; out pTwiceAll: Int64): TArray<Int64>;
begin
  SetLength(Result, Length(pGraph.Next));
  pTwiceAll:= 0;
  for var V:= 0 to High(Result) do
  begin
    Result[V]:= pGraph.Loops[V];
    for var N in pGraph.Next[V] do
      Inc(Result[V], N.Value);
    Inc(pTwiceAll, Result[V]);
  end;
end;

{ each node moves to the neighbour group with the largest gain until nothing moves; groups are numbered by their first node.
  pInit = the starting group of each node (numbers below the node count); nil = every node alone }
function OneLevel(const pGraph: TCommunityGraph; pResolution: Integer; out pGroups: Integer;
  const pInit: TArray<Integer> = nil): TArray<Integer>;
const
  GAIN_INT64_BOUND = 4.0e18; { under High(Int64) ~ 9.2e18, with room for the subtraction }
begin
  var Count:= Length(pGraph.Next);
  var Group: TArray<Integer>;
  var Total, Links: TArray<Int64>;
  SetLength(Group, Count);
  SetLength(Total, Count);
  SetLength(Links, Count);
  var TwiceAll: Int64;
  var Degree:= Degrees(pGraph, TwiceAll);
  for var V:= 0 to Count - 1 do
  begin
    Group[V]:= if pInit = nil then V else pInit[V];
    Inc(Total[Group[V]], Degree[V]);
  end;
  { the gain of every group scaled by COMMUNITY_RESOLUTION_ONE: at resolution 1.0 the same order as 2m k_in - Sigma k }
  var Scaled:= TwiceAll * COMMUNITY_RESOLUTION_ONE;
  { v210 TAILS21B (G13): r * Sigma_tot * k is bounded by r * (2m)^2; past GAIN_INT64_BOUND (a huge --resolution, or a big
    weighted graph) the Int64 product overflowed and the gains came out wrapped. Then the gain is a Double (exact below
    2^53, monotonic above); below the bound the integer path is unchanged, so every ordinary run stays byte-identical. }
  var InFloat:= (Double(pResolution) * TwiceAll * TwiceAll > GAIN_INT64_BOUND) or (Double(Scaled) * TwiceAll > GAIN_INT64_BOUND);
  var FloatGain:= function(pLinks, pTotal, pDegree: Int64): Double
    begin
      Result:= Double(Scaled) * pLinks - Double(pResolution) * pTotal * pDegree;
    end;
  var Moved:= True;
  var Round:= 0;
  while Moved and (Round < MAX_ROUNDS) do
  begin
    Moved:= False;
    Inc(Round);
    for var V:= 0 to Count - 1 do
    begin
      var Home:= Group[V];
      Dec(Total[Home], Degree[V]);
      for var N in pGraph.Next[V] do
        Inc(Links[Group[N.Key]], N.Value);
      var Best:= Home;
      if InFloat then
      begin
        var StayF:= FloatGain(Links[Home], Total[Home], Degree[V]);
        var BestF:= StayF;
        for var N in pGraph.Next[V] do
        begin
          var G:= Group[N.Key];
          var GainF:= FloatGain(Links[G], Total[G], Degree[V]);
          if (GainF > StayF) and ((GainF > BestF) or ((GainF = BestF) and (G < Best))) then
          begin
            Best:= G;
            BestF:= GainF;
          end;
        end;
      end
      else
      begin
        var Stay:= Scaled * Links[Home] - pResolution * Total[Home] * Degree[V];
        var BestGain:= Stay;
        for var N in pGraph.Next[V] do
        begin
          var G:= Group[N.Key];
          var Gain:= Scaled * Links[G] - pResolution * Total[G] * Degree[V];
          if (Gain > Stay) and ((Gain > BestGain) or ((Gain = BestGain) and (G < Best))) then
          begin
            Best:= G;
            BestGain:= Gain;
          end;
        end;
      end;
      for var N in pGraph.Next[V] do
        Links[Group[N.Key]]:= 0;
      Group[V]:= Best;
      Inc(Total[Best], Degree[V]);
      Moved:= Moved or (Best <> Home);
    end;
  end;
  var Number:= TDictionary<Integer, Integer>.Create;
  try
    for var V:= 0 to Count - 1 do
    begin
      Number.TryAdd(Group[V], Number.Count);
      Group[V]:= Number[Group[V]];
    end;
    pGroups:= Number.Count;  // dl:ok assignment-narrows@1c43 -- REVIEWED 2026-12-21 v210 INTLINT: a list/collection Count of an in-memory structure, far below MaxInt; the narrowing cannot truncate here
  finally
    Number.Free;
  end;
  Result:= Group;
end;

{ each group becomes one node }
function Merged(const pGraph: TCommunityGraph; const pGroup: TArray<Integer>; pGroups: Integer): TCommunityGraph;
begin
  Result:= Default(TCommunityGraph);
  SetLength(Result.Next, pGroups);
  SetLength(Result.Loops, pGroups);
  var Sums:= TObjectList<TDictionary<Integer, Int64>>.Create;
  try
    for var G:= 0 to pGroups - 1 do
      Sums.Add(TDictionary<Integer, Int64>.Create);
    for var V:= 0 to High(pGraph.Next) do
    begin
      var G:= pGroup[V];
      Inc(Result.Loops[G], pGraph.Loops[V]);
      for var N in pGraph.Next[V] do
        if pGroup[N.Key] = G then
          Inc(Result.Loops[G], N.Value)
        else
        begin
          var Sum: Int64:= 0;
          Sums[G].TryGetValue(pGroup[N.Key], Sum);
          Sums[G].AddOrSetValue(pGroup[N.Key], Sum + N.Value);
        end;
    end;
    for var G:= 0 to pGroups - 1 do
      Result.Next[G]:= SortedCommunityNeighbours(Sums[G]);
  finally
    Sums.Free;
  end;
end;

function LouvainCommunities(const pGraph: TCommunityGraph; out pGroups: Integer;
  pResolution: Integer = COMMUNITY_RESOLUTION_ONE): TArray<Integer>;
begin
  SetLength(Result, Length(pGraph.Next));
  for var V:= 0 to High(Result) do
    Result[V]:= V;
  pGroups:= Length(Result);
  var Graph:= pGraph;
  repeat
    var Before:= Length(Graph.Next);
    var Group:= OneLevel(Graph, pResolution, pGroups);
    for var V:= 0 to High(Result) do
      Result[V]:= Group[Result[V]];
    if pGroups = Before then
      Break;
    Graph:= Merged(Graph, Group, pGroups);
  until False;
end;

{ numbers the values of pGroup by their first appearance }
function Renumbered(const pGroup: TArray<Integer>; out pGroups: Integer): TArray<Integer>;
begin
  SetLength(Result, Length(pGroup));
  var Number:= TDictionary<Integer, Integer>.Create;
  try
    for var V:= 0 to High(pGroup) do
    begin
      Number.TryAdd(pGroup[V], Number.Count);
      Result[V]:= Number[pGroup[V]];
    end;
    pGroups:= Number.Count;
  finally
    Number.Free;
  end;
end;

{ the linked parts of every group: part numbers by their first node; a part holds the members a member reaches through
  members of its group }
function GroupParts(const pGraph: TCommunityGraph; const pGroup: TArray<Integer>; out pParts: Integer): TArray<Integer>;
begin
  SetLength(Result, Length(pGroup));
  for var V:= 0 to High(Result) do
    Result[V]:= -1;
  pParts:= 0;
  var Stack:= TStack<Integer>.Create;
  try
    for var V:= 0 to High(Result) do
      if Result[V] < 0 then
      begin
        Result[V]:= pParts;
        Stack.Push(V);
        while Stack.Count > 0 do
        begin
          var X:= Stack.Pop;
          for var N in pGraph.Next[X] do
            if (Result[N.Key] < 0) and (pGroup[N.Key] = pGroup[V]) then
            begin
              Result[N.Key]:= pParts;
              Stack.Push(N.Key);
            end;
        end;
        Inc(pParts);
      end;
  finally
    Stack.Free;
  end;
end;

function DisconnectedCommunities(const pGraph: TCommunityGraph; const pGroup: TArray<Integer>): Integer;
begin
  var Parts: Integer;
  var Part:= GroupParts(pGraph, pGroup, Parts);
  Result:= 0;
  var FirstPart:= TDictionary<Integer, Integer>.Create;   { group -> its first part }
  var Counted:= TDictionary<Integer, Boolean>.Create;
  try
    for var V:= 0 to High(pGroup) do
    begin
      var First: Integer;
      if not FirstPart.TryGetValue(pGroup[V], First) then
        FirstPart.Add(pGroup[V], Part[V])
      else if (First <> Part[V]) and Counted.TryAdd(pGroup[V], True) then
        Inc(Result);
    end;
  finally
    Counted.Free;
    FirstPart.Free;
  end;
end;

function CommunityModularity(const pGraph: TCommunityGraph; const pGroup: TArray<Integer>;
  pResolution: Integer = COMMUNITY_RESOLUTION_ONE): Double;
begin
  var TwiceAll: Int64;
  var Degree:= Degrees(pGraph, TwiceAll);
  if TwiceAll = 0 then
    Exit(0);
  var Inside:= TDictionary<Integer, Int64>.Create;
  var Total:= TDictionary<Integer, Int64>.Create;
  try
    for var V:= 0 to High(pGroup) do
    begin
      var Sum: Int64:= 0;
      Total.TryGetValue(pGroup[V], Sum);
      Total.AddOrSetValue(pGroup[V], Sum + Degree[V]);
      var Own:= pGraph.Loops[V];
      for var N in pGraph.Next[V] do
        if pGroup[N.Key] = pGroup[V] then
          Inc(Own, N.Value);
      Sum:= 0;
      Inside.TryGetValue(pGroup[V], Sum);
      Inside.AddOrSetValue(pGroup[V], Sum + Own);
    end;
    Result:= 0;
    var R:= pResolution / COMMUNITY_RESOLUTION_ONE;
    for var G in Total.Keys do
      Result:= Result + Inside[G] / TwiceAll - R * Sqr(Total[G] / TwiceAll);
  finally
    Total.Free;
    Inside.Free;
  end;
end;

{ the Leiden refinement of pPart: inside each group every node starts alone; a node still alone and well connected to its
  group joins the well-connected subgroup of the largest positive gain, ties to the lower number. Subgroups are numbered by
  their first node }
function Refined(const pGraph: TCommunityGraph; const pPart: TArray<Integer>; pResolution: Integer;
  out pCount: Integer): TArray<Integer>;
begin
  var Count:= Length(pGraph.Next);
  var TwiceAll: Int64;
  var Degree:= Degrees(pGraph, TwiceAll);
  var PartTotal, SubTotal, SubOut, Links: TArray<Int64>;
  var Sub, SubSize: TArray<Integer>;
  SetLength(PartTotal, Count);
  SetLength(SubTotal, Count);
  SetLength(SubOut, Count);
  SetLength(Links, Count);
  SetLength(Sub, Count);
  SetLength(SubSize, Count);
  for var V:= 0 to Count - 1 do
  begin
    Inc(PartTotal[pPart[V]], Degree[V]);
    Sub[V]:= V;
    SubSize[V]:= 1;
    SubTotal[V]:= Degree[V];
    for var N in pGraph.Next[V] do
      if pPart[N.Key] = pPart[V] then
        Inc(SubOut[V], N.Value);   { E(v, C - v) }
  end;
  var Scaled:= TwiceAll * COMMUNITY_RESOLUTION_ONE;
  for var V:= 0 to Count - 1 do
  begin
    var C:= pPart[V];
    if (SubSize[V] <> 1) or (Sub[V] <> V) or
      (SubOut[V] * Scaled < pResolution * Degree[V] * (PartTotal[C] - Degree[V])) then
      Continue;
    for var N in pGraph.Next[V] do
      if pPart[N.Key] = C then
        Inc(Links[Sub[N.Key]], N.Value);
    var Best:= -1;
    var BestGain: Int64:= 0;
    for var N in pGraph.Next[V] do
    begin
      var S:= Sub[N.Key];
      if (pPart[N.Key] <> C) or (S = V) or
        (SubOut[S] * Scaled < pResolution * SubTotal[S] * (PartTotal[C] - SubTotal[S])) then
        Continue;
      var Gain:= Scaled * Links[S] - pResolution * SubTotal[S] * Degree[V];
      if (Gain > 0) and ((Best < 0) or (Gain > BestGain) or ((Gain = BestGain) and (S < Best))) then
      begin
        Best:= S;
        BestGain:= Gain;
      end;
    end;
    if Best >= 0 then
    begin
      SubOut[Best]:= SubOut[Best] + SubOut[V] - 2 * Links[Best];
      Inc(SubTotal[Best], Degree[V]);
      Inc(SubSize[Best]);
      SubSize[V]:= 0;
    end;
    for var N in pGraph.Next[V] do
      Links[Sub[N.Key]]:= 0;
    if Best >= 0 then
      Sub[V]:= Best;
  end;
  Result:= Renumbered(Sub, pCount);
end;

function LeidenCommunities(const pGraph: TCommunityGraph; out pGroups: Integer;
  pResolution: Integer = COMMUNITY_RESOLUTION_ONE): TArray<Integer>;
begin
  var Map: TArray<Integer>;   { node of pGraph -> node of the current graph }
  SetLength(Map, Length(pGraph.Next));
  for var V:= 0 to High(Map) do
    Map[V]:= V;
  var Graph:= pGraph;
  var Part: TArray<Integer>:= nil;
  for var Level:= 1 to MAX_ROUNDS do
  begin
    Part:= OneLevel(Graph, pResolution, pGroups, Part);
    if pGroups = Length(Graph.Next) then
      Break;
    var SubCount: Integer;
    var Sub:= Refined(Graph, Part, pResolution, SubCount);
    if SubCount = Length(Graph.Next) then
      Break;
    var Start: TArray<Integer>;   { each subgroup starts in the group of its members }
    SetLength(Start, SubCount);
    for var V:= 0 to High(Sub) do
      Start[Sub[V]]:= Part[V];
    for var V:= 0 to High(Map) do
      Map[V]:= Sub[Map[V]];
    Graph:= Merged(Graph, Sub, SubCount);
    Part:= Start;
  end;
  SetLength(Result, Length(Map));
  for var V:= 0 to High(Map) do
    Result[V]:= Part[Map[V]];
  { a guard for the level cap: the linked parts of every group, numbered by their first node }
  Result:= GroupParts(pGraph, Result, pGroups);
end;

function TryCommunityAlgorithm(const pText: string; out pAlgorithm: TCommunityAlgorithm): Boolean;
begin
  for var A:= Low(TCommunityAlgorithm) to High(TCommunityAlgorithm) do
    if SameText(pText, COMMUNITY_ALGORITHM_NAMES[A]) then
    begin
      pAlgorithm:= A;
      Exit(True);
    end;
  pAlgorithm:= caLouvain;
  Result:= False;
end;

{ ---- FindCommunities }

function FolderPrefix(const pLeft, pRight: string): string;
begin
  if pLeft = pRight then
    Exit(pLeft);
  var A:= pLeft.Split(['/']);
  var B:= pRight.Split(['/']);
  var Same: TArray<string>;
  for var I:= 0 to Min(High(A), High(B)) do
    if SameText(A[I], B[I]) then
      Same:= Same + [A[I]]
    else
      Break;
  Result:= if Same = nil then ROOT_FOLDER else string.Join('/', Same);
end;

{ the positions of pNodes in key order: case-insensitive first, then exact }
function KeyOrder(const pNodes: TArray<TCommunityNode>): TArray<Integer>;
begin
  SetLength(Result, Length(pNodes));
  for var I:= 0 to High(Result) do
    Result[I]:= I;
  TArray.Sort<Integer>(Result, TComparer<Integer>.Construct(
    function(const pLeft, pRight: Integer): Integer
    begin
      Result:= CompareText(pNodes[pLeft].Key, pNodes[pRight].Key);
      if Result = 0 then
        Result:= CompareStr(pNodes[pLeft].Key, pNodes[pRight].Key);
      if Result = 0 then
        Result:= pLeft - pRight;
    end));
end;

type
  { a group while it is measured: its nodes in key order }
  TGroupWork = record
    Nodes: TArray<Integer>;   { graph nodes, in key order }
    Inside, Outside: Int64;
    Group: Integer;           { the number Louvain gave it }
    Stability: Double;
  end;

  { one link between two groups, before the pairs of groups with a single link are picked out }
  TBridgeWork = record
    Low, High, Left, Right: Integer;   { the two communities (lower, higher id); the two graph nodes, Left < Right }
    Weight: Int64;
  end;

{ the pairs of communities with one link between them, light enough to be a bridge. pKept: graph node -> canonical
  position; pOrder: canonical position -> input position. }
function FindBridges(const pGraph: TCommunityGraph; const pGroup, pId, pKept, pOrder: TArray<Integer>;
  const pNodes: TArray<TCommunityNode>): TArray<TCommunityBridge>;
begin
  var Links:= TList<TBridgeWork>.Create;
  var Count:= TDictionary<Int64, Integer>.Create;
  try
    for var V:= 0 to High(pGraph.Next) do
      for var N in pGraph.Next[V] do
      begin
        var A:= pId[pGroup[V]];
        var B:= pId[pGroup[N.Key]];
        if (N.Key <= V) or (A = B) then
          Continue;
        var L:= Default(TBridgeWork);
        L.Low:= Min(A, B);
        L.High:= Max(A, B);
        L.Left:= V;
        L.Right:= N.Key;
        L.Weight:= N.Value;
        Links.Add(L);
        var Pair: Int64:= Int64(L.Low) * Length(pId) + L.High;
        var Seen: Integer:= 0;
        Count.TryGetValue(Pair, Seen);
        Count.AddOrSetValue(Pair, Seen + 1);
      end;
    Links.Sort(TComparer<TBridgeWork>.Construct(
      function(const pLeft, pRight: TBridgeWork): Integer
      begin
        Result:= pLeft.Low - pRight.Low;
        if Result = 0 then
          Result:= pLeft.High - pRight.High;
        if Result = 0 then
          Result:= pLeft.Left - pRight.Left;
      end));
    Result:= nil;
    for var L in Links do
    begin
      if (Count[Int64(L.Low) * Length(pId) + L.High] <> 1) or (L.Weight > COMMUNITY_BRIDGE_MAX_WEIGHT) then
        Continue;
      var Bridge:= Default(TCommunityBridge);
      var First:= pNodes[pOrder[pKept[L.Left]]];
      Bridge.FromName:= First.Name;
      Bridge.FromPath:= First.Key;
      Bridge.ToName:= pNodes[pOrder[pKept[L.Right]]].Name;
      Bridge.FromCommunity:= pId[pGroup[L.Left]];
      Bridge.ToCommunity:= pId[pGroup[L.Right]];
      Bridge.Weight:= L.Weight;
      Result:= Result + [Bridge];
    end;
  finally
    Count.Free;
    Links.Free;
  end;
end;

function GroupsBy(const pGraph: TCommunityGraph; pAlgorithm: TCommunityAlgorithm; pResolution: Integer;
  out pGroups: Integer): TArray<Integer>;
begin
  Result:= if pAlgorithm = caLeiden then LeidenCommunities(pGraph, pGroups, pResolution) else
    LouvainCommunities(pGraph, pGroups, pResolution);
end;

{ adds to each group of pWork its stability: per step of COMMUNITY_STABILITY_STEPS the best Jaccard overlap with a group
  found at that resolution, averaged; returns the resolutions used }
function AddStability(const pGraph: TCommunityGraph; pAlgorithm: TCommunityAlgorithm; pResolution: Integer;
  var pWork: TArray<TGroupWork>): TArray<Integer>;
begin
  Result:= nil;
  for var Step in COMMUNITY_STABILITY_STEPS do
  begin
    var Resolution:= Max(1, Int64(pResolution) * Step div COMMUNITY_RESOLUTION_ONE);
    Result:= Result + [Resolution];
    var Count: Integer;
    var Other:= GroupsBy(pGraph, pAlgorithm, Resolution, Count);
    var Size: TArray<Integer>;
    SetLength(Size, Count);
    for var G in Other do
      Inc(Size[G]);
    var Overlap:= TDictionary<Integer, Integer>.Create;
    try
      for var W:= 0 to High(pWork) do
      begin
        Overlap.Clear;
        for var V in pWork[W].Nodes do
        begin
          var Shared:= 0;
          Overlap.TryGetValue(Other[V], Shared);
          Overlap.AddOrSetValue(Other[V], Shared + 1);
        end;
        var Best:= 0.0;
        for var P in Overlap do
          Best:= Max(Best, P.Value / (Length(pWork[W].Nodes) + Size[P.Key] - P.Value));
        pWork[W].Stability:= pWork[W].Stability + Best / Length(COMMUNITY_STABILITY_STEPS);
      end;
    finally
      Overlap.Free;
    end;
  end;
end;

function FindCommunities(const pNodes: TArray<TCommunityNode>; const pEdges: TArray<TCommunityEdge>;
  const pLevel: string; pResolution: Integer; pExcludeHubs: Boolean; pAlgorithm: TCommunityAlgorithm = caLouvain;
  pQuality: Boolean = False): TCommunityResult;
begin
  Result:= Default(TCommunityResult);
  Result.Computed:= True;
  Result.Algorithm:= pAlgorithm;
  Result.Quality:= pQuality;
  Result.Level:= pLevel;
  Result.Resolution:= pResolution;
  Result.Nodes:= Length(pNodes);
  var Order:= KeyOrder(pNodes);         { canonical position -> input position }
  var Canon: TArray<Integer>;            { input position -> canonical position }
  SetLength(Canon, Length(pNodes));
  for var C:= 0 to High(Order) do
    Canon[Order[C]]:= C;
  var Hub: TArray<Boolean>;
  SetLength(Hub, Length(pNodes));
  var Pairs:= TObjectList<TDictionary<Integer, Int64>>.Create;
  var Users:= TObjectList<TDictionary<Integer, Boolean>>.Create;   { canonical position -> who links to it }
  try
    for var C:= 0 to High(Order) do
    begin
      Pairs.Add(TDictionary<Integer, Int64>.Create);
      Users.Add(TDictionary<Integer, Boolean>.Create);
    end;
    { the pair weights in canonical numbers; both directions add up }
    for var E in pEdges do
    begin
      var F:= Canon[E.FromNode];
      var T:= Canon[E.ToNode];
      if F = T then
        Continue;
      Users[T].AddOrSetValue(F, True);
      var Sum: Int64:= 0;
      Pairs[F].TryGetValue(T, Sum);
      Inc(Sum, E.Weight);
      Pairs[F].AddOrSetValue(T, Sum);
      Pairs[T].AddOrSetValue(F, Sum);
    end;
    if pExcludeHubs then
      for var C:= 0 to High(Order) do
        if IsCommunityHub(Pairs[C].Count, Length(pNodes)) then  // dl:ok argument-narrows@7479 -- REVIEWED 2026-12-21 v210 INTLINT: a list/collection Count of an in-memory structure, far below MaxInt; the narrowing cannot truncate here
        begin
          Hub[C]:= True;
          Result.Hubs:= Result.Hubs + [pNodes[Order[C]].Name];
        end;
    { the graph without hubs, numbered in key order }
    var Kept: TArray<Integer>;             { graph node -> canonical position }
    var Used: TArray<Integer>;             { canonical position -> distinct kept nodes that link to it }
    var Node: TArray<Integer>;             { canonical position -> graph node, -1 for a hub }
    SetLength(Node, Length(pNodes));
    SetLength(Used, Length(pNodes));
    for var C:= 0 to High(Order) do
      if Hub[C] then
        Node[C]:= -1
      else
      begin
        Node[C]:= Length(Kept);
        Kept:= Kept + [C];
        for var U in Users[C].Keys do
          if not Hub[U] then
            Inc(Used[C]);
      end;
    var Graph:= Default(TCommunityGraph);
    SetLength(Graph.Next, Length(Kept));
    SetLength(Graph.Loops, Length(Kept));
    var Sums:= TObjectList<TDictionary<Integer, Int64>>.Create;
    try
      for var V:= 0 to High(Kept) do
      begin
        Sums.Add(TDictionary<Integer, Int64>.Create);
        for var P in Pairs[Kept[V]] do
          if Node[P.Key] >= 0 then
            Sums[V].Add(Node[P.Key], P.Value);
      end;
      for var V:= 0 to High(Kept) do
      begin
        Graph.Next[V]:= SortedCommunityNeighbours(Sums[V]);
        Inc(Result.Links, Length(Graph.Next[V]));
      end;
    finally
      Sums.Free;
    end;
    Result.Links:= Result.Links div 2;
    var Count: Integer;
    var Group:= GroupsBy(Graph, pAlgorithm, pResolution, Count);
    var Work: TArray<TGroupWork>;
    SetLength(Work, Count);
    for var V:= 0 to High(Kept) do
    begin
      Work[Group[V]].Nodes:= Work[Group[V]].Nodes + [V];
      for var N in Graph.Next[V] do
        if Group[N.Key] = Group[V] then
          Inc(Work[Group[V]].Inside, N.Value)   { counted from both ends: halved below }
        else
          Inc(Work[Group[V]].Outside, N.Value);
    end;
    if pQuality then
    begin
      Result.Modularity:= CommunityModularity(Graph, Group, pResolution);
      Result.Disconnected:= DisconnectedCommunities(Graph, Group);
      Result.StabilityResolutions:= AddStability(Graph, pAlgorithm, pResolution, Work);
    end;
    var Found: TList<TGroupWork>:= TList<TGroupWork>.Create;
    try
      for var G:= 0 to High(Work) do
      begin
        var W:= Work[G];
        W.Group:= G;
        if (W.Inside = 0) and (W.Outside = 0) then
        begin
          Inc(Result.Isolated, Length(W.Nodes));
          for var V in W.Nodes do
            Result.IsolatedNames:= Result.IsolatedNames + [pNodes[Order[Kept[V]]].Name];
        end
        else
          Found.Add(W);
      end;
      Found.Sort(TComparer<TGroupWork>.Construct(
        function(const pLeft, pRight: TGroupWork): Integer
        begin
          Result:= Length(pRight.Nodes) - Length(pLeft.Nodes);
          if Result = 0 then
            Result:= pLeft.Nodes[0] - pRight.Nodes[0];
        end));
      SetLength(Result.Communities, Found.Count);
      for var I:= 0 to Found.Count - 1 do
      begin
        var W:= Found[I];
        var Members:= Copy(W.Nodes);
        TArray.Sort<Integer>(Members, TComparer<Integer>.Construct(
          function(const pLeft, pRight: Integer): Integer
          begin
            Result:= Used[Kept[pRight]] - Used[Kept[pLeft]];
            if Result = 0 then
              Result:= pLeft - pRight;
          end));
        var C:= Default(TCommunity);
        C.Id:= I;
        C.Size:= Length(Members);
        C.Inside:= W.Inside div 2;
        C.Outside:= W.Outside;
        C.Folder:= pNodes[Order[Kept[Members[0]]]].Folder;
        for var M in Members do
        begin
          var N:= pNodes[Order[Kept[M]]];
          C.Members:= C.Members + [N.Name];
          C.Folder:= FolderPrefix(C.Folder, N.Folder);
        end;
        C.Caption:= Format('%s (%s)', [pNodes[Order[Kept[Members[0]]]].UnitName, C.Folder]);
        C.Stability:= W.Stability;
        Result.Communities[I]:= C;
      end;
      var Id: TArray<Integer>;               { Louvain group -> community id, -1 = none }
      SetLength(Id, Count);
      for var G:= 0 to High(Id) do
        Id[G]:= -1;
      for var I:= 0 to Found.Count - 1 do
        Id[Found[I].Group]:= I;
      Result.Bridges:= FindBridges(Graph, Group, Id, Kept, Order, pNodes);
      if pQuality then
      begin
        var Weighted:= 0.0;
        var Members:= 0;
        for var C in Result.Communities do
        begin
          Weighted:= Weighted + C.Stability * C.Size;
          Inc(Members, C.Size);
        end;
        Result.Stability:= if Members = 0 then 0 else Weighted / Members;
      end;
    finally
      Found.Free;
    end;
  finally
    Users.Free;
    Pairs.Free;
  end;
end;

function CommunityCohesion(const pCommunity: TCommunity): Double;
begin
  var All:= pCommunity.Inside + pCommunity.Outside;
  Result:= if All = 0 then 0 else pCommunity.Inside / All;
end;

function CommunityResolutionText(pResolution: Integer): string;
begin
  Result:= Format('%d.%.3d', [pResolution div COMMUNITY_RESOLUTION_ONE, pResolution mod COMMUNITY_RESOLUTION_ONE]);
  while Result.EndsWith('0') and not Result.EndsWith('.0') do
    Result:= Result.Substring(0, Length(Result) - 1);
end;

function TryCommunityResolution(const pText: string; out pResolution: Integer): Boolean;
begin
  pResolution:= 0;
  var Parts:= pText.Split(['.']);
  if (Length(Parts) < 1) or (Length(Parts) > 2) or (Parts[0] = '') then
    Exit(False);
  for var Part in Parts do
    for var Ch in Part do
      if not CharInSet(Ch, ['0'..'9']) then
        Exit(False);
  var Whole: Integer;
  if (Length(Parts[0]) > THOUSANDTHS_DIGITS + THOUSANDTHS_DIGITS) or not TryStrToInt(Parts[0], Whole) then
    Exit(False);
  var Fraction:= 0;
  if Length(Parts) = 2 then
  begin
    if Parts[1] = '' then
      Exit(False);
    var Digits:= (Parts[1] + '000').Substring(0, THOUSANDTHS_DIGITS);
    Fraction:= StrToInt(Digits);
  end;
  pResolution:= Whole * COMMUNITY_RESOLUTION_ONE + Fraction;
  Result:= pResolution > 0;
end;

function StepsText(const pResult: TCommunityResult): string;
begin
  Result:= '';
  for var R in pResult.StabilityResolutions do
    Result:= Result + (if Result = '' then '' else ', ') + CommunityResolutionText(R);  // dl:ok concat-in-loop@bbe4 -- REVIEWED 2026-12-21 v210 INT21h: COMMUNITY_STABILITY_STEPS has 4 entries
end;

function MemberCapOf(pMemberCap: Integer): Integer;
begin
  Result:= if pMemberCap < 1 then COMMUNITY_DEFAULT_MEMBERS else pMemberCap;
end;

function CommunityCapOf(const pResult: TCommunityResult; pCommunityCap: Integer): Integer;
begin
  Result:= Length(pResult.Communities);
  if (pCommunityCap >= 1) and (pCommunityCap < Result) then
    Result:= pCommunityCap;
end;

procedure AppendCommunitiesText(const pSb: TStringBuilder; const pResult: TCommunityResult;
  pCommunityCap, pMemberCap: Integer);
begin
  var MemberCap:= MemberCapOf(pMemberCap);
  var Shown:= CommunityCapOf(pResult, pCommunityCap);
  var Hubs:= if pResult.Hubs = nil then 'none' else string.Join(', ', pResult.Hubs);
  var Algorithm:= if pResult.Algorithm = caLouvain then '' else
    'algorithm ' + COMMUNITY_ALGORITHM_NAMES[pResult.Algorithm] + ', ';
  pSb.AppendFormat('communities: %d (level %s, %sresolution %s; %d %ss, %d links, %d isolated; hubs left out: %s)',
    [Length(pResult.Communities), pResult.Level, Algorithm, CommunityResolutionText(pResult.Resolution), pResult.Nodes,
    pResult.Level, pResult.Links, pResult.Isolated, Hubs]).AppendLine;
  if pResult.Quality then
    pSb.Append(Format('quality: modularity %.3f, %d disconnected, stability %.2f across resolutions %s',
      [pResult.Modularity, pResult.Disconnected, pResult.Stability, StepsText(pResult)],
      TFormatSettings.Invariant)).AppendLine;
  if pResult.Communities = nil then
  begin
    pSb.AppendLine('  (none)');
    Exit;
  end;
  for var I:= 0 to Shown - 1 do
  begin
    var C:= pResult.Communities[I];
    var Stable:= if pResult.Quality then Format('  stability %.2f', [C.Stability], TFormatSettings.Invariant) else '';
    pSb.Append(Format('  #%d  %d members  cohesion %.2f%s  %s', [C.Id, C.Size, CommunityCohesion(C), Stable, C.Caption],
      TFormatSettings.Invariant)).AppendLine;
    var Names:= Copy(C.Members, 0, MemberCap);
    pSb.Append('      ').Append(string.Join(', ', Names)).AppendLine;
    if C.Size > MemberCap then
      pSb.AppendFormat('      -- %d omitted by cap %d; rerun with --limit %d', [C.Size - MemberCap, MemberCap, C.Size]).AppendLine;
  end;
  if Shown < Length(pResult.Communities) then
    pSb.AppendFormat('  -- %d omitted by cap %d; rerun with --limit %d', [Length(pResult.Communities) - Shown, Shown,
      Length(pResult.Communities)]).AppendLine;
end;

function CommunitiesToJsonArray(const pResult: TCommunityResult; pCommunityCap, pMemberCap: Integer): TJSONArray;
begin
  var MemberCap:= MemberCapOf(pMemberCap);
  Result:= TJSONArray.Create;
  for var I:= 0 to CommunityCapOf(pResult, pCommunityCap) - 1 do
  begin
    var C:= pResult.Communities[I];
    var Row:= TJSONObject.Create;
    Result.AddElement(Row);
    Row.AddPair('id', TJSONNumber.Create(C.Id));
    Row.AddPair('size', TJSONNumber.Create(C.Size));
    Row.AddPair('cohesion', TJSONNumber.Create(RoundTo(CommunityCohesion(C), COHESION_DECIMALS)));
    if pResult.Quality then
      Row.AddPair('stability', TJSONNumber.Create(RoundTo(C.Stability, COHESION_DECIMALS)));
    Row.AddPair('inside', TJSONNumber.Create(C.Inside));
    Row.AddPair('outside', TJSONNumber.Create(C.Outside));
    Row.AddPair('label', C.Caption);
    Row.AddPair('folder', C.Folder);
    Row.AddPair('omitted', TJSONNumber.Create(Max(0, C.Size - MemberCap)));
    var Names:= TJSONArray.Create;
    Row.AddPair('members', Names);
    for var M:= 0 to Min(C.Size, MemberCap) - 1 do
      Names.Add(C.Members[M]);
  end;
end;

function CommunitiesToJson(const pResult: TCommunityResult; pMemberCap: Integer): string;
begin
  var Root:= TJSONObject.Create;
  try
    Root.AddPair('schema', COMMUNITY_SCHEMA);
    Root.AddPair('level', pResult.Level);
    Root.AddPair('resolution', CommunityResolutionText(pResult.Resolution));
    if (pResult.Algorithm <> caLouvain) or pResult.Quality then
      Root.AddPair('algorithm', COMMUNITY_ALGORITHM_NAMES[pResult.Algorithm]);
    Root.AddPair('nodes', TJSONNumber.Create(pResult.Nodes));
    Root.AddPair('links', TJSONNumber.Create(pResult.Links));
    Root.AddPair('isolated', TJSONNumber.Create(pResult.Isolated));
    if pResult.Quality then
    begin
      Root.AddPair('modularity', TJSONNumber.Create(RoundTo(pResult.Modularity, MODULARITY_DECIMALS)));
      Root.AddPair('disconnected', TJSONNumber.Create(pResult.Disconnected));
      Root.AddPair('stability', TJSONNumber.Create(RoundTo(pResult.Stability, COHESION_DECIMALS)));
      var Steps:= TJSONArray.Create;
      Root.AddPair('stability_resolutions', Steps);
      for var R in pResult.StabilityResolutions do
        Steps.Add(CommunityResolutionText(R));
    end;
    var Hubs:= TJSONArray.Create;
    Root.AddPair('hubs_excluded', Hubs);
    for var H in pResult.Hubs do
      Hubs.Add(H);
    Root.AddPair('communities', CommunitiesToJsonArray(pResult, 0, pMemberCap));
    Result:= Root.ToJSON + sLineBreak;
  finally
    Root.Free;
  end;
end;

end.
