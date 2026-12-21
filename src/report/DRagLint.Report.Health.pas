unit DRagLint.Report.Health;

{ drag-lint 1.69 (lane CHART-REPORT; GDK-2, GRAPHIFY-4) -- `drag-lint report`: the codebase health summary an AI
  (or a person) reads first. Three graph-level findings over the resolved call graph of the project's OWN routines:

    god nodes        routines with an outlying number of distinct callers + callees
    god units        units with an outlying number of distinct calling + called units
    surprising       call edges between folders that otherwise barely touch, or that run against the
                     dominant direction between two folders

  Library code is a STUB here, never a node: a file the project file does not name (RTL, VCL, DevExpress, Spring4D,
  ...) contributes no routine and no edge; its counts are reported in the `excluded` block so the cut is visible.
  The metric definitions (thresholds and why) are the wiki page docs\wiki\report.md; the constants below are those
  numbers. Pure: no store, no file system -- DRagLint.Report.HealthStore loads the graph. }

interface

uses
  System.Generics.Collections,
  DRagLint.Graph.Community;

const
  /// <summary>Rows each section shows when --limit is not given.</summary>
  HEALTH_DEFAULT_TOP = 10;
  /// <summary>Floor of the god threshold: below 10 distinct neighbours nothing is a god, whatever the spread.</summary>
  HEALTH_MIN_DEGREE = 10;
  /// <summary>The god threshold is mean + 3 standard deviations of the connected nodes' degrees.</summary>
  HEALTH_SIGMA = 3;
  /// <summary>A god node is a "hub" when it has at least this many distinct callers AND callees.</summary>
  HEALTH_ROLE_MIN = 3;
  /// <summary>A folder pair joined by at most this many call edges (both directions) is a rare link.</summary>
  HEALTH_RARE_MAX = 2;
  /// <summary>A folder takes part in a rare link only with at least this many connected routines.</summary>
  HEALTH_MIN_CLUSTER = 5;
  /// <summary>A direction is against the flow when its reverse carries at least this many times its calls.</summary>
  HEALTH_FLOW_RATIO = 10;
  /// <summary>Role: many distinct callers and many distinct callees.</summary>
  ROLE_HUB = 'hub';
  /// <summary>Role: called from many places, calls (almost) nothing itself.</summary>
  ROLE_WIDELY_USED = 'widely-used';
  /// <summary>Role: calls into many places, called from (almost) nowhere.</summary>
  ROLE_ORCHESTRATOR = 'orchestrator';
  /// <summary>Surprise reason: the edge runs against the dominant direction between its two folders.</summary>
  REASON_AGAINST_FLOW = 'against-flow';
  /// <summary>Surprise reason: two sizeable, unrelated folders touch at one or two call sites only.</summary>
  REASON_RARE_LINK = 'rare-link';
  /// <summary>Surprise reason: the only link between two communities (DRagLint.Graph.Community), light enough to be a bridge.</summary>
  REASON_CROSS_COMMUNITY = 'cross-community';
  /// <summary>Pairs of surprising connections that get a call-path question and a key path: the first two of the list
  /// get a key path.</summary>
  KEY_PATH_TOP = 2;
  /// <summary>The hop cap of a key path and of the call-path question lines.</summary>
  KEY_PATH_MAX_DEPTH = 8;
  /// <summary>God nodes that get a butterfly question.</summary>
  NEXT_BUTTERFLY_TOP = 3;
  /// <summary>Question kind: `ask butterfly` on a god node.</summary>
  NEXT_KIND_BUTTERFLY = 'butterfly';
  /// <summary>Question kind: `call-path` between the two ends of a surprising connection.</summary>
  NEXT_KIND_CALL_PATH = 'call-path';
  /// <summary>Question kind: `cycles --plan` when the units form a cycle.</summary>
  NEXT_KIND_CYCLES = 'cycles';
  /// <summary>Question kind: `ask architecture` on the biggest community.</summary>
  NEXT_KIND_ARCHITECTURE = 'architecture';
  /// <summary>Key path step: a call edge.</summary>
  VIA_CALL = 'call';
  /// <summary>Key path step: a uses link between two units.</summary>
  VIA_USES = 'uses';

type
  /// <summary>One routine of the project's own code (a call-graph node).</summary>
  THealthNode = record
    /// <summary>The symbol id (unique key).</summary>
    Id: Int64;
    /// <summary>The qualified name.</summary>
    QName: string;
    /// <summary>The declaring unit (file stem).</summary>
    UnitName: string;
    /// <summary>The folder of the unit relative to the common root of the own files; '.' = the root itself.</summary>
    Cluster: string;
    /// <summary>The declaring file.</summary>
    Path: string;
    /// <summary>The declaration line.</summary>
    Line: Integer;
  end;

  /// <summary>One distinct resolved call: caller routine -> callee routine, both own code.</summary>
  THealthEdge = record
    /// <summary>The calling routine's id.</summary>
    FromId: Int64;
    /// <summary>The called routine's id.</summary>
    ToId: Int64;
    /// <summary>The first call site's line (in the caller's file).</summary>
    Line: Integer;
  end;

  /// <summary>What the report left out as library stubs, so the cut is visible.</summary>
  THealthExcluded = record
    /// <summary>Indexed files that are not own code.</summary>
    LibraryFiles: Integer;
    /// <summary>Routines declared in those files.</summary>
    LibraryRoutines: Integer;
    /// <summary>Distinct own-routine -> library-routine call pairs (resolved, not counted as edges).</summary>
    CallsIntoLibrary: Integer;
    /// <summary>Call sites in own code whose target is outside the index (external_target: RTL/VCL without a
    /// library index).</summary>
    ExternalCalls: Integer;
  end;

  /// <summary>The loaded graph: own routines, the distinct own->own calls between them and the exclusion counts.</summary>
  THealthInput = record
    /// <summary>Own routines.</summary>
    Nodes: TArray<THealthNode>;
    /// <summary>Distinct own->own calls; self-calls and edges naming an unknown node are ignored.</summary>
    Edges: TArray<THealthEdge>;
    /// <summary>The library-stub counts.</summary>
    Excluded: THealthExcluded;
    /// <summary>Number of own files.</summary>
    OwnFiles: Integer;
    /// <summary>How own code was told from library code, one phrase (printed in the scope line).</summary>
    ScopeRule: string;
    /// <summary>The common root folder of the own files (clusters are relative to it).</summary>
    Root: string;
  end;

  /// <summary>The god threshold of one degree distribution.</summary>
  THealthThreshold = record
    /// <summary>Mean degree of the connected nodes (degree &gt;= 1).</summary>
    Mean: Double;
    /// <summary>Population standard deviation of those degrees.</summary>
    Sd: Double;
    /// <summary>max(HEALTH_MIN_DEGREE, ceil(Mean + HEALTH_SIGMA * Sd)); a node with degree &gt;= Value is a god.</summary>
    Value: Integer;
    /// <summary>Number of connected nodes.</summary>
    Connected: Integer;
    /// <summary>Number of nodes at or above Value.</summary>
    Gods: Integer;
  end;

  /// <summary>One god node or god unit row.</summary>
  THealthRank = record
    /// <summary>The routine's qualified name, or the unit name.</summary>
    Name: string;
    /// <summary>The declaring unit (= Name for a unit row).</summary>
    UnitName: string;
    /// <summary>The folder (cluster) of the declaring file.</summary>
    Cluster: string;
    /// <summary>The declaring file.</summary>
    Path: string;
    /// <summary>The declaration line (1 for a unit).</summary>
    Line: Integer;
    /// <summary>Distinct callers (routines, or units for a unit row).</summary>
    FanIn: Integer;
    /// <summary>Distinct callees (routines, or units for a unit row).</summary>
    FanOut: Integer;
    /// <summary>ROLE_HUB, ROLE_WIDELY_USED or ROLE_ORCHESTRATOR.</summary>
    Role: string;
  end;

  /// <summary>One surprising call edge.</summary>
  THealthSurprise = record
    /// <summary>REASON_AGAINST_FLOW or REASON_RARE_LINK.</summary>
    Reason: string;
    /// <summary>The caller's folder.</summary>
    FromCluster: string;
    /// <summary>The callee's folder.</summary>
    ToCluster: string;
    /// <summary>The calling routine.</summary>
    Caller: string;
    /// <summary>The called routine.</summary>
    Callee: string;
    /// <summary>The caller's file.</summary>
    Path: string;
    /// <summary>The first call site's line.</summary>
    Line: Integer;
    /// <summary>Call edges FromCluster -> ToCluster.</summary>
    PairCalls: Integer;
    /// <summary>Call edges ToCluster -> FromCluster.</summary>
    ReverseCalls: Integer;
  end;

  /// <summary>One folder -> folder aggregate of the call graph (the DOT map's edges).</summary>
  THealthPair = record
    /// <summary>The calling folder.</summary>
    FromCluster: string;
    /// <summary>The called folder.</summary>
    ToCluster: string;
    /// <summary>Distinct routine edges between them in this direction.</summary>
    Calls: Integer;
    /// <summary>True when at least one of those edges is a surprise.</summary>
    Surprising: Boolean;
  end;

  /// <summary>One "question to ask next": a drag-lint command line that runs as written.</summary>
  THealthNextStep = record
    /// <summary>NEXT_KIND_BUTTERFLY, NEXT_KIND_CALL_PATH, NEXT_KIND_CYCLES or NEXT_KIND_ARCHITECTURE.</summary>
    Kind: string;
    /// <summary>The command line, starting with drag-lint; --db names the index when the report knows it.</summary>
    Command: string;
    /// <summary>Why the report suggests it.</summary>
    Why: string;
  end;

  /// <summary>The key path of one surprising pair.</summary>
  THealthKeyPath = record
    /// <summary>The first end (the caller, or the first unit in key order).</summary>
    FromName: string;
    /// <summary>The second end.</summary>
    ToName: string;
    /// <summary>VIA_CALL or VIA_USES.</summary>
    Via: string;
    /// <summary>Links on the path.</summary>
    Hops: Integer;
    /// <summary>The names on the path, FromName first.</summary>
    Path: TArray<string>;
  end;

  /// <summary>The analysed health report. Owns its lists.</summary>
  /// <remarks>
  /// Every list is sorted deterministically (see AnalyzeHealth); not thread-safe.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Report.Health.pas) ?, DRagLint.Report.Health.AnalyzeHealth (DRagLint.Report.Health.pas), DRagLint.Report.Health.CollectSurprises (DRagLint.Report.Health.pas) ?, DRagLint.Report.Health.HealthToJson (DRagLint.Report.Health.pas) ?, DRagLint.Report.Health.HealthToText (DRagLint.Report.Health.pas) ? (+2 more)</para>
  /// <para>Used in units: DRagLint.Report.Health, DRagLint.Report.HealthStore</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  THealthReport = class
  strict private
    FGodNodes: TList<THealthRank>;
    FGodUnits: TList<THealthRank>;
    FSurprises: TList<THealthSurprise>;
    FPairs: TList<THealthPair>;
    FClusterSizes: TDictionary<string, Integer>;
    FExcluded: THealthExcluded;
    FOwnFiles: Integer;
    FRoutines: Integer;
    FEdges: Integer;
    FScopeRule: string;
    FRoot: string;
    FNodeThreshold: THealthThreshold;
    FUnitThreshold: THealthThreshold;
    FCommunities: TCommunityResult;
    FDbPath: string;
    FCycleGroups: Integer;
  public
    /// <summary>The input's counts, copied.</summary>
    property Excluded: THealthExcluded read FExcluded write FExcluded;
    /// <summary>Own files.</summary>
    property OwnFiles: Integer read FOwnFiles write FOwnFiles;
    /// <summary>Own routines.</summary>
    property Routines: Integer read FRoutines write FRoutines;
    /// <summary>Distinct own->own call edges counted.</summary>
    property Edges: Integer read FEdges write FEdges;
    /// <summary>The own-code rule phrase.</summary>
    property ScopeRule: string read FScopeRule write FScopeRule;
    /// <summary>The common root of the own files.</summary>
    property Root: string read FRoot write FRoot;
    /// <summary>The routine-level threshold.</summary>
    property NodeThreshold: THealthThreshold read FNodeThreshold write FNodeThreshold;
    /// <summary>The unit-level threshold.</summary>
    property UnitThreshold: THealthThreshold read FUnitThreshold write FUnitThreshold;
    /// <summary>The unit communities (DRagLint.Graph.Community) the caller found; Computed = False leaves the section out.</summary>
    property Communities: TCommunityResult read FCommunities write FCommunities;
    /// <summary>The index the report was made from; names --db in the questions. '' leaves --db out.</summary>
    property DbPath: string read FDbPath write FDbPath;
    /// <summary>Cycle groups of units (the cycles verb); the caller counts them. 0 = no cycles question.</summary>
    property CycleGroups: Integer read FCycleGroups write FCycleGroups;
    /// <summary>Constructor: creates the report with empty lists.</summary>
    constructor Create;
    /// <summary>Frees the lists.</summary>
    destructor Destroy; override;
    /// <summary>Routines at or above NodeThreshold.Value: degree desc, then name.</summary>
    property GodNodes: TList<THealthRank> read FGodNodes;
    /// <summary>Units at or above UnitThreshold.Value: degree desc, then name.</summary>
    property GodUnits: TList<THealthRank> read FGodUnits;
    /// <summary>Surprising edges: against-flow first (reverse calls desc), then rare links (product of the two
    /// folder sizes desc); ties by folder names, then caller, then callee.</summary>
    property Surprises: TList<THealthSurprise> read FSurprises;
    /// <summary>Every folder -> folder aggregate, by folder names.</summary>
    property Pairs: TList<THealthPair> read FPairs;
    /// <summary>Connected routines per folder.</summary>
    property ClusterSizes: TDictionary<string, Integer> read FClusterSizes;
  end;

/// <summary>The god threshold of a degree distribution.</summary>
/// <param name="pDegrees">One degree per node; zeros (unconnected nodes) are ignored.</param>
/// <returns>Mean and population sd of the non-zero degrees, Value = max(HEALTH_MIN_DEGREE,
/// ceil(Mean + HEALTH_SIGMA * Sd)) and the count of degrees &gt;= Value. An empty input gives Value =
/// HEALTH_MIN_DEGREE and zero counts.</returns>
/// <remarks>
/// Mean + 3 sd: call-graph degrees are long-tailed, so this marks the outliers of THIS project (about
/// the top 1 %) instead of a fixed number that is too low for a big project and too high for a small one; the
/// floor keeps a tiny project from calling a routine with 4 callers a god.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Report.Health.CollectGods (DRagLint.Report.Health.pas)</para>
/// <para>Calls: Default, Double, System.Math.Ceil/1</para>
/// <para>Returns: Default(THealthThreshold)</para>
/// <seealso cref="System.Math.Ceil"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function HealthThreshold(const pDegrees: TArray<Integer>): THealthThreshold;  // dl:ok unused-public-symbol@5a1b -- REVIEWED 2026-12-13 CHART-REPORT: public for the white-box tests (DLTester v169chartreport Analysis), which the engine index does not hold

/// <summary>The role of a god node or unit.</summary>
/// <param name="pFanIn">Distinct callers.</param>
/// <param name="pFanOut">Distinct callees.</param>
/// <returns>ROLE_HUB when both are &gt;= HEALTH_ROLE_MIN; else ROLE_WIDELY_USED when the fan-out is below it;
/// else ROLE_ORCHESTRATOR.</returns>
function HealthRole(pFanIn, pFanOut: Integer): string;  // dl:ok unused-public-symbol@0650 -- REVIEWED 2026-12-13 CHART-REPORT: public for the white-box tests (DLTester v169chartreport Analysis), which the engine index does not hold

/// <summary>Analyses a loaded graph into the health report.</summary>
/// <param name="pInput">The own routines, the distinct own->own calls and the stub counts.</param>
/// <returns>A new report; the caller frees it.</returns>
/// <remarks>
/// <para>Degree of a routine = distinct callers + distinct callees (a self-call is not an edge). God nodes = routines
/// whose degree reaches HealthThreshold of all routine degrees.</para>
/// <para>Units: the routine edges folded to unit -> unit (same-unit edges dropped); a unit's degree = distinct
/// calling units + distinct called units; god units by the same threshold rule over the unit degrees.</para>
/// <para>Surprises, per folder pair A -> B (A &lt;&gt; B) with n edges and r = edges B -> A: against-flow when
/// r &gt;= HEALTH_FLOW_RATIO * n (the minor direction of a pair whose traffic is one-way); else rare-link when n + r &lt;= HEALTH_RARE_MAX, both
/// folders have &gt;= HEALTH_MIN_CLUSTER connected routines and neither folder contains the other. Every edge of
/// such a pair is one row.</para>
/// </remarks>
function AnalyzeHealth(const pInput: THealthInput): THealthReport;

/// <summary>The report as text: scope, excluded, god nodes, god units, surprising connections, and, when the caller set
/// computed communities, the graph header line, the cross-community kind of surprise, the communities and the isolated
/// units.</summary>
/// <param name="pReport">The analysed report.</param>
/// <param name="pTop">Rows per section (communities, and members per community); below 1 = HEALTH_DEFAULT_TOP. A cut section
/// says how many it omitted.</param>
/// <returns>The text, CRLF lines.</returns>
function HealthToText(const pReport: THealthReport; pTop: Integer): string;

/// <summary>The report as one JSON document (schema "report/1").</summary>
/// <param name="pReport">The analysed report.</param>
/// <param name="pTop">Rows per section; below 1 = HEALTH_DEFAULT_TOP.</param>
/// <returns>{schema, scope{own_files,routines,edges,rule,root}, excluded{library_files,library_routines,
/// calls_into_library,external_calls}, god_nodes{threshold,mean,sd,connected,total,omitted,rows[{name,unit,path,
/// line,fan_in,fan_out,degree,role}]}, god_units{...same}, surprising{total,omitted,rows[{reason,from_cluster,
/// to_cluster,caller,callee,path,line,pair_calls,reverse_calls}]}, communities[{id,size,cohesion,inside,outside,label,folder,
/// omitted,members[]}], stats{nodes,edges,communities,library_excluded}, isolated{total,omitted,rows[unit names]} (all three only
/// when the caller set computed communities; capped by pTop as the text). With communities, surprising rows also hold the
/// cross-community kind (caller/callee = the two units, from_cluster/to_cluster = community labels, pair_calls = link
/// weight, plus from_community/to_community).</returns>
function HealthToJson(const pReport: THealthReport; pTop: Integer): string;

/// <summary>The folder map as Graphviz DOT through the shared report DOT writer (DRagLint.Report.DotGraph).</summary>
/// <param name="pReport">The analysed report.</param>
/// <returns>One node per folder (caption: folder, connected routines, god nodes in it), one weighted edge per folder
/// pair ("xN" = call edges), surprising pairs red and bold with the text "surprising".</returns>
function HealthToDot(const pReport: THealthReport): string;

implementation

uses
  System.SysUtils,
  System.Math,
  System.JSON,
  System.Generics.Defaults,
  DRagLint.Report.DotGraph;

const
  /// <summary>The edge text of a surprising folder pair in the DOT map.</summary>
  REASON_SURPRISING = 'surprising';

constructor THealthReport.Create;
begin
  inherited Create;
  FGodNodes:= TList<THealthRank>.Create;
  FGodUnits:= TList<THealthRank>.Create;
  FSurprises:= TList<THealthSurprise>.Create;
  FPairs:= TList<THealthPair>.Create;
  FClusterSizes:= TDictionary<string, Integer>.Create;
end;

destructor THealthReport.Destroy;
begin
  FClusterSizes.Free;
  FPairs.Free;
  FSurprises.Free;
  FGodUnits.Free;
  FGodNodes.Free;
  inherited Destroy;
end;

const
  /// <summary>Separator of a two-part dictionary key (never in a name or a path).</summary>
  KEY_SEP = #1;
  /// <summary>The root folder's cluster name.</summary>
  ROOT_CLUSTER = '.';
  /// <summary>JSON schema id.</summary>
  SCHEMA_ID = 'report/1';
  /// <summary>Decimals of mean / sd in the output.</summary>
  STAT_DECIMALS = -2;
  /// <summary>Keeps an exact integer mean + 3 sd (floating noise above it) from rounding up a whole step.</summary>
  CEIL_EPSILON = 1E-9;

/// <summary>The count stored under pKey; 0 when absent.</summary>
function ValueOf(const pDict: TDictionary<string, Integer>; const pKey: string): Integer;
begin
  if not pDict.TryGetValue(pKey, Result) then Result:= 0;
end;

function HealthThreshold(const pDegrees: TArray<Integer>): THealthThreshold;
var
  D: Integer;
  Sum, SumSq, Variance: Double;
begin
  Result:= Default(THealthThreshold);
  Sum:= 0;
  SumSq:= 0;
  for D in pDegrees do
    if D > 0 then
    begin
      Inc(Result.Connected);
      Sum:= Sum + D;
      SumSq:= SumSq + Sqr(Double(D));
    end;
  if Result.Connected > 0 then
  begin
    Result.Mean:= Sum / Result.Connected;
    Variance:= SumSq / Result.Connected - Sqr(Result.Mean);
    Result.Sd:= if Variance > 0 then Sqrt(Variance) else 0;
  end;
  Result.Value:= Ceil(Result.Mean + HEALTH_SIGMA * Result.Sd - CEIL_EPSILON);
  if Result.Value < HEALTH_MIN_DEGREE then Result.Value:= HEALTH_MIN_DEGREE;
  for D in pDegrees do
    if D >= Result.Value then Inc(Result.Gods);
end;

function HealthRole(pFanIn, pFanOut: Integer): string;
begin
  if (pFanIn >= HEALTH_ROLE_MIN) and (pFanOut >= HEALTH_ROLE_MIN) then Result:= ROLE_HUB
  else if pFanOut < HEALTH_ROLE_MIN then Result:= ROLE_WIDELY_USED
  else Result:= ROLE_ORCHESTRATOR;
end;

/// <summary>True when one folder contains the other (or either is the root): a call between them is not "distant".</summary>
function ClustersNested(const pA, pB: string): Boolean;
begin
  Result:= (pA = ROOT_CLUSTER) or (pB = ROOT_CLUSTER) or pA.StartsWith(pB + PathDelim, True) or
    pB.StartsWith(pA + PathDelim, True);
end;

/// <summary>Degree desc, then name (ordinal).</summary>
function CompareRanks(const pL, pR: THealthRank): Integer;
begin
  Result:= (pR.FanIn + pR.FanOut) - (pL.FanIn + pL.FanOut);
  if Result = 0 then Result:= CompareStr(pL.Name, pR.Name);
end;

/// <summary>Collects the rows at or above the threshold of their degrees, sorted.</summary>
function CollectGods(const pRows: TList<THealthRank>; const pAll: TList<THealthRank>): THealthThreshold;
var
  Degrees: TArray<Integer>;
  I: Integer;
begin
  SetLength(Degrees, pAll.Count);
  for I:= 0 to pAll.Count - 1 do Degrees[I]:= pAll[I].FanIn + pAll[I].FanOut;
  Result:= HealthThreshold(Degrees);
  for I:= 0 to pAll.Count - 1 do
    if Degrees[I] >= Result.Value then pRows.Add(pAll[I]);
  pRows.Sort(TComparer<THealthRank>.Construct(CompareRanks));
end;

/// <summary>Judges every folder pair (against-flow, rare-link), fills the report's pairs and surprise rows, sorted.</summary>
procedure CollectSurprises(const pRep: THealthReport; const pInput: THealthInput; const pIx: TDictionary<Int64, Integer>;
  const pEdges: TList<THealthEdge>; const pPairCalls: TDictionary<string, Integer>);
var
  Surprising: TDictionary<string, string>;
  S: THealthSurprise;
  Pair: THealthPair;
  N: THealthNode;
  E: THealthEdge;
  A, I, Rev, Size, FromIx, ToIx: Integer;
  Key, CA, CB, Reason: string;
begin
  Surprising:= TDictionary<string, string>.Create;
  try
    { surprising folder pairs }
    for Key in pPairCalls.Keys do
    begin
      I:= Key.IndexOf(KEY_SEP);
      CA:= Key.Substring(0, I);
      CB:= Key.Substring(I + 1);
      A:= pPairCalls[Key];
      Rev:= ValueOf(pPairCalls, CB + KEY_SEP + CA);
      Reason:= '';
      if Rev >= HEALTH_FLOW_RATIO * A then Reason:= REASON_AGAINST_FLOW
      else if (A + Rev <= HEALTH_RARE_MAX) and (ValueOf(pRep.ClusterSizes, CA) >= HEALTH_MIN_CLUSTER) and
        (ValueOf(pRep.ClusterSizes, CB) >= HEALTH_MIN_CLUSTER) and not ClustersNested(CA, CB) then
        Reason:= REASON_RARE_LINK;
      if Reason <> '' then Surprising.Add(Key, Reason);
      Pair.FromCluster:= CA;
      Pair.ToCluster:= CB;
      Pair.Calls:= A;
      Pair.Surprising:= Reason <> '';
      pRep.Pairs.Add(Pair);
    end;
    pRep.Pairs.Sort(TComparer<THealthPair>.Construct(
      function(const pL, pR: THealthPair): Integer
      begin
        Result:= CompareStr(pL.FromCluster, pR.FromCluster);
        if Result = 0 then Result:= CompareStr(pL.ToCluster, pR.ToCluster);
      end));

    for E in pEdges do
    begin
      if not pIx.TryGetValue(E.FromId, FromIx) or not pIx.TryGetValue(E.ToId, ToIx) then Continue;
      N:= pInput.Nodes[FromIx];
      CB:= pInput.Nodes[ToIx].Cluster;
      Key:= N.Cluster + KEY_SEP + CB;
      if not Surprising.TryGetValue(Key, Reason) then Continue;
      S.Reason:= Reason;
      S.FromCluster:= N.Cluster;
      S.ToCluster:= CB;
      S.Caller:= N.QName;
      S.Callee:= pInput.Nodes[ToIx].QName;
      S.Path:= N.Path;
      S.Line:= E.Line;
      S.PairCalls:= pPairCalls[Key];
      S.ReverseCalls:= ValueOf(pPairCalls, CB + KEY_SEP + N.Cluster);
      pRep.Surprises.Add(S);
    end;
    pRep.Surprises.Sort(TComparer<THealthSurprise>.Construct(
      function(const pL, pR: THealthSurprise): Integer
      begin
        Result:= Ord(pL.Reason <> REASON_AGAINST_FLOW) - Ord(pR.Reason <> REASON_AGAINST_FLOW);
        if (Result = 0) and (pL.Reason = REASON_AGAINST_FLOW) then Result:= pR.ReverseCalls - pL.ReverseCalls;
        if (Result = 0) and (pL.Reason = REASON_RARE_LINK) then
        begin
          Size:= ValueOf(pRep.ClusterSizes, pR.FromCluster) * ValueOf(pRep.ClusterSizes, pR.ToCluster);
          Result:= Size - ValueOf(pRep.ClusterSizes, pL.FromCluster) *
            ValueOf(pRep.ClusterSizes, pL.ToCluster);
        end;
        if Result = 0 then Result:= CompareStr(pL.FromCluster, pR.FromCluster);
        if Result = 0 then Result:= CompareStr(pL.ToCluster, pR.ToCluster);
        if Result = 0 then Result:= CompareStr(pL.Caller, pR.Caller);
        if Result = 0 then Result:= CompareStr(pL.Callee, pR.Callee);
      end));
  finally
    Surprising.Free;
  end;
end;

function AnalyzeHealth(const pInput: THealthInput): THealthReport;
var
  Rep: THealthReport;
  Ix: TDictionary<Int64, Integer>;
  Seen: TDictionary<string, Boolean>;
  Edges: TList<THealthEdge>;
  FanIn, FanOut: TArray<Integer>;
  UnitIn, UnitOut: TDictionary<string, Integer>;
  UnitPath: TDictionary<string, string>;
  UnitCluster: TDictionary<string, string>;
  PairCalls: TDictionary<string, Integer>;
  All: TList<THealthRank>;
  Rank: THealthRank;
  E: THealthEdge;
  N: THealthNode;
  A, B, I: Integer;
  Key, UA, UB, CA, CB: string;
begin
  Rep:= THealthReport.Create;
  Ix:= TDictionary<Int64, Integer>.Create;
  Seen:= TDictionary<string, Boolean>.Create;
  Edges:= TList<THealthEdge>.Create;
  UnitIn:= TDictionary<string, Integer>.Create;
  UnitOut:= TDictionary<string, Integer>.Create;
  UnitPath:= TDictionary<string, string>.Create;
  UnitCluster:= TDictionary<string, string>.Create;
  PairCalls:= TDictionary<string, Integer>.Create;
  All:= TList<THealthRank>.Create;
  try
    Rep.Excluded:= pInput.Excluded;
    Rep.OwnFiles:= pInput.OwnFiles;
    Rep.ScopeRule:= pInput.ScopeRule;
    Rep.Root:= pInput.Root;
    Rep.Routines:= Length(pInput.Nodes);
    for I:= 0 to High(pInput.Nodes) do
    begin
      Ix.AddOrSetValue(pInput.Nodes[I].Id, I);
      if not UnitPath.ContainsKey(pInput.Nodes[I].UnitName) then
      begin
        UnitPath.Add(pInput.Nodes[I].UnitName, pInput.Nodes[I].Path);
        UnitCluster.Add(pInput.Nodes[I].UnitName, pInput.Nodes[I].Cluster);
      end;
    end;

    { distinct routine edges: no self-call, no unknown end, no duplicate }
    SetLength(FanIn, Length(pInput.Nodes));
    SetLength(FanOut, Length(pInput.Nodes));
    for E in pInput.Edges do
    begin
      if (E.FromId = E.ToId) or not Ix.TryGetValue(E.FromId, A) or not Ix.TryGetValue(E.ToId, B) then Continue;
      Key:= IntToStr(E.FromId) + KEY_SEP + IntToStr(E.ToId);
      if Seen.ContainsKey(Key) then Continue;
      Seen.Add(Key, True);
      Edges.Add(E);
      Inc(FanOut[A]);
      Inc(FanIn[B]);
      { unit level }
      UA:= pInput.Nodes[A].UnitName;
      UB:= pInput.Nodes[B].UnitName;
      Key:= UA + KEY_SEP + UB;
      if (UA <> UB) and not Seen.ContainsKey(Key) then
      begin
        Seen.Add(Key, True);
        UnitOut.AddOrSetValue(UA, ValueOf(UnitOut, UA) + 1);
        UnitIn.AddOrSetValue(UB, ValueOf(UnitIn, UB) + 1);
      end;
      { folder level }
      CA:= pInput.Nodes[A].Cluster;
      CB:= pInput.Nodes[B].Cluster;
      if CA <> CB then
      begin
        Key:= CA + KEY_SEP + CB;
        PairCalls.AddOrSetValue(Key, ValueOf(PairCalls, Key) + 1);
      end;
    end;
    Rep.Edges:= Integer(Edges.Count); // an in-memory list, far below 2^31  // dl:ok nativeint-truncation@2789 -- REVIEWED 2026-12-21 v210 INTLINT: a list/collection Count of an in-memory structure, far below MaxInt; the narrowing cannot truncate here

    { god nodes }
    for I:= 0 to High(pInput.Nodes) do
    begin
      N:= pInput.Nodes[I];
      if FanIn[I] + FanOut[I] > 0 then
        Rep.ClusterSizes.AddOrSetValue(N.Cluster, ValueOf(Rep.ClusterSizes, N.Cluster) + 1);
      Rank:= Default(THealthRank);
      Rank.Name:= N.QName;
      Rank.UnitName:= N.UnitName;
      Rank.Cluster:= N.Cluster;
      Rank.Path:= N.Path;
      Rank.Line:= N.Line;
      Rank.FanIn:= FanIn[I];
      Rank.FanOut:= FanOut[I];
      Rank.Role:= HealthRole(Rank.FanIn, Rank.FanOut);
      All.Add(Rank);
    end;
    Rep.NodeThreshold:= CollectGods(Rep.GodNodes, All);

    { god units }
    All.Clear;
    for Key in UnitPath.Keys do
    begin
      Rank:= Default(THealthRank);
      Rank.Name:= Key;
      Rank.UnitName:= Key;
      Rank.Cluster:= UnitCluster[Key];
      Rank.Path:= UnitPath[Key];
      Rank.Line:= 1;
      Rank.FanIn:= ValueOf(UnitIn, Key);
      Rank.FanOut:= ValueOf(UnitOut, Key);
      Rank.Role:= HealthRole(Rank.FanIn, Rank.FanOut);
      All.Add(Rank);
    end;
    Rep.UnitThreshold:= CollectGods(Rep.GodUnits, All);

    CollectSurprises(Rep, pInput, Ix, Edges, PairCalls);
    Result:= Rep;
    Rep:= nil;
  finally
    All.Free;
    PairCalls.Free;
    UnitCluster.Free;
    UnitPath.Free;
    UnitOut.Free;
    UnitIn.Free;
    Edges.Free;
    Seen.Free;
    Ix.Free;
    Rep.Free;
  end;
end;

/// <summary>The cross-community surprises of a report: the bridges of its computed communities.</summary>
function CrossCount(const pReport: THealthReport): Integer;
begin
  Result:= if pReport.Communities.Computed then Length(pReport.Communities.Bridges) else 0;
end;

/// <summary>The label of a community by id, for a surprise row.</summary>
function CommunityLabel(const pReport: THealthReport; pId: Integer): string;
begin
  Result:= pReport.Communities.Communities[pId].Caption;
end;

/// <summary>The cap of a section: pTop, or the default below 1.</summary>
function TopOf(pTop: Integer): Integer;
begin
  Result:= if pTop < 1 then HEALTH_DEFAULT_TOP else pTop;
end;

/// <summary>Appends the "omitted by cap" line when the section was cut (same shape as overview's).</summary>
procedure AppendCap(const pSb: TStringBuilder; pShown, pTotal, pCap: Integer);
begin
  if pTotal > pShown then
    pSb.AppendFormat('  -- %d omitted by cap %d; rerun with --limit %d', [pTotal - pShown, pCap, pTotal]).AppendLine;
end;

/// <summary>Appends a god section (nodes or units).</summary>
procedure AppendGods(const pSb: TStringBuilder; const pTitle, pWhat: string; const pRows: TList<THealthRank>;
  const pT: THealthThreshold; pCap: Integer);
var
  Shown: Integer;
  R: THealthRank;
begin
  pSb.Append(Format('%s: %d of %d connected %s at degree >= %d (max(%d, ceil(mean %.2f + %d x sd %.2f)))',
    [pTitle, pRows.Count, pT.Connected, pWhat, pT.Value, HEALTH_MIN_DEGREE, pT.Mean, HEALTH_SIGMA, pT.Sd],
    TFormatSettings.Invariant)).AppendLine;
  if pRows.Count = 0 then
  begin
    pSb.AppendLine('  (none)');
    Exit;
  end;
  pSb.AppendLine('  degree     in    out  role          name  (file:line)');
  Shown:= 0;
  for R in pRows do
  begin
    if Shown >= pCap then Break;
    pSb.AppendFormat('  %6d %6d %6d  %-12s  %s  (%s:%d)', [R.FanIn + R.FanOut, R.FanIn, R.FanOut, R.Role, R.Name,
      R.Path, R.Line]).AppendLine;
    Inc(Shown);
  end;
  AppendCap(pSb, Shown, Integer(pRows.Count), pCap);  // dl:ok nativeint-truncation@cb30 -- REVIEWED 2026-12-21 v210 INTLINT: a list/collection Count of an in-memory structure, far below MaxInt; the narrowing cannot truncate here
end;

type
  { the two ends of one surprising pair, in report order }
  THealthPairEnds = record
    FromName, ToName, Via, Reason: string;
  end;

function NewEnds(const pFrom, pTo, pVia, pReason: string): THealthPairEnds;
begin
  Result.FromName:= pFrom;
  Result.ToName:= pTo;
  Result.Via:= pVia;
  Result.Reason:= pReason;
end;

function NewStep(const pKind, pCommand, pWhy: string): THealthNextStep;
begin
  Result.Kind:= pKind;
  Result.Command:= pCommand;
  Result.Why:= pWhy;
end;

function NewKeyPath(const pFrom, pTo, pVia: string; pHops: Integer; const pPath: TArray<string>): THealthKeyPath;
begin
  Result.FromName:= pFrom;
  Result.ToName:= pTo;
  Result.Via:= pVia;
  Result.Hops:= pHops;
  Result.Path:= pPath;
end;

{ the surprising pairs: folder kinds first (the order of the list), then the bridges between communities }
function PairEnds(const pReport: THealthReport): TArray<THealthPairEnds>;
begin
  Result:= nil;
  for var S in pReport.Surprises do
    Result:= Result + [NewEnds(S.Caller, S.Callee, VIA_CALL, S.Reason)];
  for var B in pReport.Communities.Bridges do
    Result:= Result + [NewEnds(B.FromName, B.ToName, VIA_USES, REASON_CROSS_COMMUNITY)];
end;

{ a path or name as one word of a command line }
function CommandWord(const pText: string): string;
begin
  Result:= if (pText = '') or (pText.IndexOfAny([' ', '"']) >= 0) then '"' + pText.Replace('"', '''') + '"' else pText;
end;

/// <summary>The "questions to ask next" of a report: drag-lint commands, in this order: `ask butterfly` on the top
/// NEXT_BUTTERFLY_TOP god nodes, `call-path` for each surprising pair (folder kinds first, then cross-community),
/// `cycles --plan` when CycleGroups &gt; 0, `ask architecture` on the most used unit of the biggest community.</summary>
/// <param name="pReport">The analysed report.</param>
/// <param name="pTop">Call-path questions; below 1 = HEALTH_DEFAULT_TOP.</param>
/// <returns>The questions; empty unless the report has computed communities and at least one thing to ask. Derived from
/// the report only (no AI, no database access); every command is read-only.</returns>
function HealthNextSteps(const pReport: THealthReport; pTop: Integer): TArray<THealthNextStep>;
begin
  Result:= nil;
  if not pReport.Communities.Computed then
    Exit;
  var Db:= if pReport.DbPath = '' then '' else ' --db ' + CommandWord(pReport.DbPath);
  for var I:= 0 to Min(NEXT_BUTTERFLY_TOP, pReport.GodNodes.Count) - 1 do
  begin
    var G:= pReport.GodNodes[I];
    Result:= Result + [NewStep(NEXT_KIND_BUTTERFLY, 'drag-lint ask butterfly --target ' +
      CommandWord(G.Name) + Db, Format('god node %s: degree %d, role %s', [G.Name, G.FanIn + G.FanOut, G.Role]))];
  end;
  var Pairs:= PairEnds(pReport);
  for var I:= 0 to Min(TopOf(pTop), Length(Pairs)) - 1 do
    Result:= Result + [NewStep(NEXT_KIND_CALL_PATH, Format('drag-lint call-path --from %s --to %s ' +
      '--max-depth %d', [CommandWord(Pairs[I].FromName), CommandWord(Pairs[I].ToName), KEY_PATH_MAX_DEPTH]) + Db,
      Format('%s: %s -- %s', [Pairs[I].Reason, Pairs[I].FromName, Pairs[I].ToName]))];
  if pReport.CycleGroups > 0 then
    Result:= Result + [NewStep(NEXT_KIND_CYCLES, 'drag-lint cycles --plan' + Db,
      Format('%d cycle group(s) of units', [pReport.CycleGroups]))];
  if pReport.Communities.Communities <> nil then
  begin
    var Biggest:= pReport.Communities.Communities[0];
    Result:= Result + [NewStep(NEXT_KIND_ARCHITECTURE, 'drag-lint ask architecture --target ' +
      CommandWord(Biggest.Members[0]) + Db, Format('the biggest community: %d members, %s', [Biggest.Size,
      Biggest.Caption]))];
  end;
end;

/// <summary>The key paths of a report: one per each of the first KEY_PATH_TOP surprising pairs (folder kinds first, then
/// cross-community).</summary>
/// <param name="pReport">The analysed report.</param>
/// <returns>A surprise is a direct link, so its path is one hop (VIA_CALL for a call edge, VIA_USES for a link between
/// two communities); the `call-path` question with --max-depth KEY_PATH_MAX_DEPTH asks the index the same. Empty unless
/// the report has computed communities and a surprising pair.</returns>
function HealthKeyPaths(const pReport: THealthReport): TArray<THealthKeyPath>;
begin
  Result:= nil;
  if not pReport.Communities.Computed then
    Exit;
  var Pairs:= PairEnds(pReport);
  for var I:= 0 to Min(KEY_PATH_TOP, Length(Pairs)) - 1 do
    Result:= Result + [NewKeyPath(Pairs[I].FromName, Pairs[I].ToName, Pairs[I].Via, 1,
      [Pairs[I].FromName, Pairs[I].ToName])];
end;

/// <summary>Appends the questions and the key paths, each section only when it has a row.</summary>
procedure AppendNextText(const pSb: TStringBuilder; const pReport: THealthReport; pCap: Integer);
begin
  var Steps:= HealthNextSteps(pReport, pCap);
  if Steps <> nil then
  begin
    pSb.AppendLine;
    pSb.AppendLine('questions to ask next (drag-lint commands, read-only; each runs as written):');
    for var S in Steps do
      pSb.Append('  ').AppendLine(S.Command);
  end;
  var Paths:= HealthKeyPaths(pReport);
  if Paths <> nil then
  begin
    pSb.AppendLine;
    pSb.AppendFormat('key paths (the top %d surprising pairs, at most %d hops):', [KEY_PATH_TOP, KEY_PATH_MAX_DEPTH]).AppendLine;
    for var P in Paths do
    begin
      var Unit_:= if P.Hops = 1 then 'hop' else 'hops';
      pSb.AppendFormat('  %s  (%d %s, %s)', [string.Join(' -> ', P.Path), P.Hops, Unit_, P.Via]).AppendLine;
    end;
  end;
end;

/// <summary>Adds next_questions and key_paths to the report document, each only when it has a row.</summary>
procedure AddNextJson(const pRoot: TJSONObject; const pReport: THealthReport; pCap: Integer);
begin
  var Steps:= HealthNextSteps(pReport, pCap);
  if Steps <> nil then
  begin
    var Arr:= TJSONArray.Create;
    pRoot.AddPair('next_questions', Arr);
    for var S in Steps do
    begin
      var Row:= TJSONObject.Create;
      Arr.AddElement(Row);
      Row.AddPair('kind', S.Kind);
      Row.AddPair('command', S.Command);
      Row.AddPair('why', S.Why);
    end;
  end;
  var Paths:= HealthKeyPaths(pReport);
  if Paths <> nil then
  begin
    var Arr:= TJSONArray.Create;
    pRoot.AddPair('key_paths', Arr);
    for var P in Paths do
    begin
      var Row:= TJSONObject.Create;
      Arr.AddElement(Row);
      Row.AddPair('from', P.FromName);
      Row.AddPair('to', P.ToName);
      Row.AddPair('via', P.Via);
      Row.AddPair('hops', TJSONNumber.Create(P.Hops));
      var Names:= TJSONArray.Create;
      Row.AddPair('path', Names);
      for var N in P.Path do
        Names.Add(N);
    end;
  end;
end;

/// <summary>Appends the isolated units: own units no own unit uses and that use no own unit.</summary>
procedure AppendIsolated(const pSb: TStringBuilder; const pCommunities: TCommunityResult; pCap: Integer);
begin
  var Names:= pCommunities.IsolatedNames;
  pSb.AppendFormat('isolated units: %d (no own unit uses them and they use none; not dead code, the project file may name them)',
    [Length(Names)]).AppendLine;
  if Names = nil then
  begin
    pSb.AppendLine('  (none)');
    Exit;
  end;
  var Shown:= Min(pCap, Length(Names));
  pSb.Append('  ').Append(string.Join(', ', Copy(Names, 0, Shown))).AppendLine;
  AppendCap(pSb, Shown, Length(Names), pCap);
end;

function HealthToText(const pReport: THealthReport; pTop: Integer): string;
var
  Sb: TStringBuilder;
  Cap, Shown, Against, Cross, I: Integer;
  S: THealthSurprise;
  B: TCommunityBridge;
begin
  Cap:= TopOf(pTop);
  Sb:= TStringBuilder.Create;
  try
    Sb.AppendLine('drag-lint report -- codebase health of the own code (metrics: wiki page "report")');
    Sb.AppendFormat('scope: %d own files (%s), %d routines, %d distinct calls between them; root %s',
      [pReport.OwnFiles, pReport.ScopeRule, pReport.Routines, pReport.Edges, pReport.Root]).AppendLine;
    Sb.AppendFormat('excluded (library stubs, never nodes or edges): %d library files, %d routines in them, ' +
      '%d calls into them, %d call sites to unindexed externals (RTL/VCL)', [pReport.Excluded.LibraryFiles,
      pReport.Excluded.LibraryRoutines, pReport.Excluded.CallsIntoLibrary, pReport.Excluded.ExternalCalls]).AppendLine;
    if pReport.Communities.Computed then
      Sb.AppendFormat('graph: nodes %d, edges %d, communities %d, library excluded %d', [pReport.Communities.Nodes,
        pReport.Communities.Links, Length(pReport.Communities.Communities), pReport.Excluded.LibraryFiles]).AppendLine;
    Sb.AppendLine;
    AppendGods(Sb, 'god nodes', 'routines', pReport.GodNodes, pReport.NodeThreshold, Cap);
    Sb.AppendLine;
    AppendGods(Sb, 'god units', 'units', pReport.GodUnits, pReport.UnitThreshold, Cap);
    Sb.AppendLine;
    Against:= 0;
    for S in pReport.Surprises do
      if S.Reason = REASON_AGAINST_FLOW then Inc(Against);
    Cross:= CrossCount(pReport);
    Sb.AppendFormat('surprising connections: %d (%d %s, %d %s', [pReport.Surprises.Count + Cross, Against,
      REASON_AGAINST_FLOW, pReport.Surprises.Count - Against, REASON_RARE_LINK]);
    if pReport.Communities.Computed then
      Sb.AppendFormat(', %d %s', [Cross, REASON_CROSS_COMMUNITY]);
    Sb.AppendLine(')');
    if pReport.Surprises.Count + Cross = 0 then Sb.AppendLine('  (none)')
    else
    begin
      Sb.AppendLine('  reason        from -> to  (calls this way / the other way)  caller -> callee  (file:line)');
      Shown:= 0;
      for S in pReport.Surprises do
      begin
        if Shown >= Cap then Break;
        Sb.AppendFormat('  %-12s  %s -> %s  (%d / %d)  %s -> %s  (%s:%d)', [S.Reason, S.FromCluster, S.ToCluster,
          S.PairCalls, S.ReverseCalls, S.Caller, S.Callee, S.Path, S.Line]).AppendLine;
        Inc(Shown);
      end;
      for I:= 0 to Cross - 1 do
      begin
        if Shown >= Cap then Break;
        B:= pReport.Communities.Bridges[I];
        Sb.AppendFormat('  %-12s  #%d %s -> #%d %s  (link weight %d)  %s -- %s  (%s:1)', [REASON_CROSS_COMMUNITY,
          B.FromCommunity, CommunityLabel(pReport, B.FromCommunity), B.ToCommunity, CommunityLabel(pReport, B.ToCommunity),
          B.Weight, B.FromName, B.ToName, B.FromPath]).AppendLine;
        Inc(Shown);
      end;
      AppendCap(Sb, Shown, Integer(pReport.Surprises.Count) + Cross, Cap);  // dl:ok nativeint-truncation@1acc -- REVIEWED 2026-12-21 v210 INTLINT: a list/collection Count of an in-memory structure, far below MaxInt; the narrowing cannot truncate here
    end;
    if pReport.Communities.Computed then
    begin
      Sb.AppendLine;
      AppendCommunitiesText(Sb, pReport.Communities, Cap, Cap);
      Sb.AppendLine;
      AppendIsolated(Sb, pReport.Communities, Cap);
      AppendNextText(Sb, pReport, Cap);
    end
    else if pReport.Communities.Note <> '' then
    begin
      Sb.AppendLine;
      Sb.AppendLine('communities: not computed (' + pReport.Communities.Note + ')');
    end;
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

/// <summary>A god section as JSON.</summary>
function GodsToJson(const pRows: TList<THealthRank>; const pT: THealthThreshold; pCap: Integer): TJSONObject;
var
  Arr: TJSONArray;
  Row: TJSONObject;
  I: Integer;
  R: THealthRank;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('threshold', TJSONNumber.Create(pT.Value));
  Result.AddPair('mean', TJSONNumber.Create(RoundTo(pT.Mean, STAT_DECIMALS)));
  Result.AddPair('sd', TJSONNumber.Create(RoundTo(pT.Sd, STAT_DECIMALS)));
  Result.AddPair('connected', TJSONNumber.Create(pT.Connected));
  Result.AddPair('total', TJSONNumber.Create(pRows.Count));
  Result.AddPair('omitted', TJSONNumber.Create(Max(0, pRows.Count - pCap)));
  Arr:= TJSONArray.Create;
  Result.AddPair('rows', Arr);
  for I:= 0 to Min(pRows.Count, pCap) - 1 do
  begin
    R:= pRows[I];
    Row:= TJSONObject.Create;
    Row.AddPair('name', R.Name);
    Row.AddPair('unit', R.UnitName);
    Row.AddPair('path', R.Path);
    Row.AddPair('line', TJSONNumber.Create(R.Line));
    Row.AddPair('fan_in', TJSONNumber.Create(R.FanIn));
    Row.AddPair('fan_out', TJSONNumber.Create(R.FanOut));
    Row.AddPair('degree', TJSONNumber.Create(R.FanIn + R.FanOut));
    Row.AddPair('role', R.Role);
    Arr.AddElement(Row);
  end;
end;

function HealthToJson(const pReport: THealthReport; pTop: Integer): string;
var
  Root, Obj, Row: TJSONObject;
  Arr: TJSONArray;
  Cap, I: Integer;
  S: THealthSurprise;
begin
  Cap:= TopOf(pTop);
  Root:= TJSONObject.Create;
  try
    Root.AddPair('schema', SCHEMA_ID);
    Obj:= TJSONObject.Create;
    Root.AddPair('scope', Obj);
    Obj.AddPair('own_files', TJSONNumber.Create(pReport.OwnFiles));
    Obj.AddPair('routines', TJSONNumber.Create(pReport.Routines));
    Obj.AddPair('edges', TJSONNumber.Create(pReport.Edges));
    Obj.AddPair('rule', pReport.ScopeRule);
    Obj.AddPair('root', pReport.Root);
    Obj:= TJSONObject.Create;
    Root.AddPair('excluded', Obj);
    Obj.AddPair('library_files', TJSONNumber.Create(pReport.Excluded.LibraryFiles));
    Obj.AddPair('library_routines', TJSONNumber.Create(pReport.Excluded.LibraryRoutines));
    Obj.AddPair('calls_into_library', TJSONNumber.Create(pReport.Excluded.CallsIntoLibrary));
    Obj.AddPair('external_calls', TJSONNumber.Create(pReport.Excluded.ExternalCalls));
    Root.AddPair('god_nodes', GodsToJson(pReport.GodNodes, pReport.NodeThreshold, Cap));
    Root.AddPair('god_units', GodsToJson(pReport.GodUnits, pReport.UnitThreshold, Cap));
    Obj:= TJSONObject.Create;
    Root.AddPair('surprising', Obj);
    Obj.AddPair('total', TJSONNumber.Create(pReport.Surprises.Count + CrossCount(pReport)));
    Obj.AddPair('omitted', TJSONNumber.Create(Max(0, pReport.Surprises.Count + CrossCount(pReport) - Cap)));
    Arr:= TJSONArray.Create;
    Obj.AddPair('rows', Arr);
    for I:= 0 to Min(pReport.Surprises.Count, Cap) - 1 do
    begin
      S:= pReport.Surprises[I];
      Row:= TJSONObject.Create;
      Row.AddPair('reason', S.Reason);
      Row.AddPair('from_cluster', S.FromCluster);
      Row.AddPair('to_cluster', S.ToCluster);
      Row.AddPair('caller', S.Caller);
      Row.AddPair('callee', S.Callee);
      Row.AddPair('path', S.Path);
      Row.AddPair('line', TJSONNumber.Create(S.Line));
      Row.AddPair('pair_calls', TJSONNumber.Create(S.PairCalls));
      Row.AddPair('reverse_calls', TJSONNumber.Create(S.ReverseCalls));
      Arr.AddElement(Row);
    end;
    for I:= Min(pReport.Surprises.Count, Cap) to Min(pReport.Surprises.Count + CrossCount(pReport), Cap) - 1 do
    begin
      var B:= pReport.Communities.Bridges[I - pReport.Surprises.Count];
      Row:= TJSONObject.Create;
      Row.AddPair('reason', REASON_CROSS_COMMUNITY);
      Row.AddPair('from_cluster', CommunityLabel(pReport, B.FromCommunity));
      Row.AddPair('to_cluster', CommunityLabel(pReport, B.ToCommunity));
      Row.AddPair('caller', B.FromName);
      Row.AddPair('callee', B.ToName);
      Row.AddPair('path', B.FromPath);
      Row.AddPair('line', TJSONNumber.Create(1));
      Row.AddPair('pair_calls', TJSONNumber.Create(B.Weight));
      Row.AddPair('reverse_calls', TJSONNumber.Create(0));
      Row.AddPair('from_community', TJSONNumber.Create(B.FromCommunity));
      Row.AddPair('to_community', TJSONNumber.Create(B.ToCommunity));
      Arr.AddElement(Row);
    end;
    if pReport.Communities.Computed then
    begin
      Root.AddPair('communities', CommunitiesToJsonArray(pReport.Communities, Cap, Cap));
      Obj:= TJSONObject.Create;
      Root.AddPair('stats', Obj);
      Obj.AddPair('nodes', TJSONNumber.Create(pReport.Communities.Nodes));
      Obj.AddPair('edges', TJSONNumber.Create(pReport.Communities.Links));
      Obj.AddPair('communities', TJSONNumber.Create(Length(pReport.Communities.Communities)));
      Obj.AddPair('library_excluded', TJSONNumber.Create(pReport.Excluded.LibraryFiles));
      Obj:= TJSONObject.Create;
      Root.AddPair('isolated', Obj);
      var Names:= pReport.Communities.IsolatedNames;
      Obj.AddPair('total', TJSONNumber.Create(Length(Names)));
      Obj.AddPair('omitted', TJSONNumber.Create(Max(0, Length(Names) - Cap)));
      Arr:= TJSONArray.Create;
      Obj.AddPair('rows', Arr);
      for I:= 0 to Min(Length(Names), Cap) - 1 do
        Arr.Add(Names[I]);
      AddNextJson(Root, pReport, Cap);
    end;
    Result:= Root.Format(2) + sLineBreak;
  finally
    Root.Free;
  end;
end;

function HealthToDot(const pReport: THealthReport): string;
var
  G: TDotGraph;
  Names: TArray<string>;
  Gods: TDictionary<string, Integer>;
  R: THealthRank;
  P: THealthPair;
  Name: string;
begin
  G:= TDotGraph.Create('DragLintHealth');
  Gods:= TDictionary<string, Integer>.Create;
  try
    for R in pReport.GodNodes do Gods.AddOrSetValue(R.Cluster, ValueOf(Gods, R.Cluster) + 1);
    Names:= pReport.ClusterSizes.Keys.ToArray;
    TArray.Sort<string>(Names);
    for Name in Names do
      G.AddNode(Name, '', Format('%s (%d routines, %d god)', [Name, pReport.ClusterSizes[Name],
        ValueOf(Gods, Name)]));
    for P in pReport.Pairs do
    begin
      if P.Surprising then G.AddEdge(P.FromCluster, P.ToCluster, '', REASON_SURPRISING, True);
      G.AddWeightedEdge(P.FromCluster, P.ToCluster, P.Calls);
    end;
    Result:= G.Render;
  finally
    Gods.Free;
    G.Free;
  end;
end;

end.
