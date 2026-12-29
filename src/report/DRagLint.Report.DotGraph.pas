unit DRagLint.Report.DotGraph;

{ drag-lint 1.69 (lane SHOW-GRAPH) -- the ONE Graphviz DOT writer of the graph-shaped report verbs (butterfly,
  reverse-calltree, implementors, graph, cycles). Owner 2026-12-11, seen on the InsertChild butterfly sample:
  (1) parallel edges (two call sites) are merged into ONE edge labelled "x2"; (2) a node is labelled with its short
  name (Class.Method) and its unit on a second line, the full name is the tooltip; (3) nodes are coloured by unit with
  a legend, and the root node is highlighted. The rules live here, not in the IDE plugin, so every verb and every
  viewer draws the same picture. The node ID stays the full qualified name, so a viewer can re-root on a click.

  Pure: no store, no file system. The caller resolves units (TDotUnitOf) and feeds nodes and edges; Render is
  deterministic (insertion order everywhere, no hash-order output). }

interface

uses
  System.Generics.Collections,
  DRagLint.Core.OutputEncoding,
  DRagLint.Report.RCallTree;

type
  /// <summary>Maps a node ID (a qualified name) to the unit that declares it; '' when unknown.</summary>
  TDotUnitOf = reference to function(const pId: string): string;

  /// <summary>A directed graph that renders as Graphviz DOT with the shared drag-lint report style.</summary>
  /// <remarks>
  /// <para>Edges: AddEdge called again for the same (from, to) pair never adds a second arrow. The pair counts its
  /// DISTINCT non-empty sites (a call site such as "Unit:120"); a count of two or more is drawn as the label "xN".
  /// Without sites the pair counts once (a tree that reaches the same edge twice is not two call sites).
  /// AddWeightedEdge sets an explicit count instead (graph's reference counts).</para>
  /// <para>Colours: one fill per unit in order of first appearance, from a fixed 12-colour palette (wraps); a node
  /// without a unit gets the neutral fill. The legend (one swatch per unit) is drawn when two or more units are
  /// present, as one row at the bottom of the picture (the graph label). The root keeps its unit colour and gets a thick dark-red border.</para>
  /// <para>Highlighted edges (cycles: the edge the fix breaks) are red and bold; the flag is sticky.</para>
  /// <para>Provenance (1.69 CHART-CONF, GDK-3): every edge is EXTRACTED (a resolved fact in the index) or INFERRED
  /// (name-only / heuristic) with a confidence, mapped from the index confidence word by DotEdgeConfidence. An
  /// extracted edge stays the plain solid arrow and carries the graph-level edge tooltip "EXTRACTED 1.00"; an
  /// inferred edge is dashed and lighter, its label ends with "inferred 0.50" (after any text and "xN") and its
  /// tooltip says INFERRED. Merging: one extracted site makes the pair extracted (a proven target upgrades the
  /// guess); otherwise the pair keeps the highest score of its sites. AddWeightedEdge sets one confidence for the pair. The legend
  /// row gains an "Edges:" part (solid = extracted, dashed = inferred) whenever an inferred edge is drawn, even with
  /// fewer than two units.</para>
  /// <para>Not thread-safe. Owns its lists; no reference to the caller's data is kept.</para>
  /// </remarks>
  TDotGraph = class
  strict private
    type
      TDotNode = record
        Id: string;
        UnitName: string;
        Caption: string;
      end;
      TDotEdge = record
        FromId: string;
        ToId: string;
        Text: string;
        Weight: Integer;
        Highlight: Boolean;
        Extracted: Boolean;
        Score: Double;
      end;
      TDotCluster = record
        Caption: string;
        Ids: TArray<string>;
      end;
    var
      FName: string;
      FRankDir: string;
      FRootId: string;
      FUnitOf: TDotUnitOf;
      FNodes: TList<TDotNode>;
      FNodeIndex: TDictionary<string, Integer>;
      FEdges: TList<TDotEdge>;
      FEdgeIndex: TDictionary<string, Integer>;
      FSites: TDictionary<string, Boolean>;
      FUnits: TList<string>;
      FLegendTitle: string;
      FClusters: TList<TDotCluster>;
      FNotes: TList<TArray<string>>; { id, text, target }
      FNodeLimit: Integer;
      FLimitHint: string;
    function KeptNodes: TDictionary<string, Boolean>;
    function KeptEdges(pNodes: TDictionary<string, Boolean>): TArray<TDotEdge>;
    function EnsureNode(const pId: string): Integer;
    function EnsureEdge(const pFrom, pTo: string): Integer;
    function UnitColour(const pUnit: string): string;
    procedure AddTree(const pNode: TRCallNode; pCalleeTree: Boolean);
  public
    /// <summary>Creates an empty graph.</summary>
    /// <param name="pName">The DOT graph name (an identifier, e.g. DragLintButterfly).</param>
    /// <param name="pRankDir">The Graphviz rankdir (LR, TB, ...).</param>
    constructor Create(const pName: string; const pRankDir: string = 'LR');
    /// <summary>Frees the lists.</summary>
    destructor Destroy; override;
    /// <summary>Adds a node, or completes an existing one.</summary>
    /// <param name="pId">The node ID: the qualified name (unit name for a unit graph).</param>
    /// <param name="pUnit">The declaring unit; '' = ask UnitOf when set, else none. The first non-empty unit wins.</param>
    /// <param name="pCaption">An explicit first label line; '' = DotShortLabel of the ID.</param>
    procedure AddNode(const pId: string; const pUnit: string = ''; const pCaption: string = '');
    /// <summary>Marks the root node (adds it when missing). The root is drawn first and highlighted.</summary>
    /// <param name="pId">The root node ID.</param>
    procedure SetRoot(const pId: string);
    /// <summary>Adds the edge pFrom -> pTo, or counts one more distinct site on it.</summary>
    /// <param name="pFrom">The source node ID (added when missing).</param>
    /// <param name="pTo">The target node ID (added when missing).</param>
    /// <param name="pSite">The call site ("Unit:line"); '' = no site information.</param>
    /// <param name="pText">A fixed edge text (implementors: "implements"); shown before the "xN" count.</param>
    /// <param name="pHighlight">True = draw this edge red and bold (sticky).</param>
    /// <param name="pConfidence">The index confidence word of this site ('certain', 'ambiguous', 'name-only', ...);
    /// '' = a fact the caller drew itself (extracted). See DotEdgeConfidence.</param>
    procedure AddEdge(const pFrom, pTo: string; const pSite: string = ''; const pText: string = '';
      pHighlight: Boolean = False; const pConfidence: string = '');
    /// <summary>Adds the edge pFrom -> pTo with an explicit count (replaces the site count).</summary>
    /// <param name="pFrom">The source node ID.</param>
    /// <param name="pTo">The target node ID.</param>
    /// <param name="pWeight">The count; drawn as "xN" when two or more, and as the Graphviz weight.</param>
    /// <param name="pConfidence">The index confidence word (DotEdgeConfidence); '' = extracted.</param>
    procedure AddWeightedEdge(const pFrom, pTo: string; pWeight: Integer; const pConfidence: string = '');
    /// <summary>2.2 (G15): a rationale note drawn as a light-yellow note box with a dotted line to the node it explains.</summary>
    /// <param name="pId">A node ID of its own, unique in the graph.</param>
    /// <param name="pText">The note text; cut for the box, whole in the tooltip.</param>
    /// <param name="pTarget">The ID of the node the note explains; a note whose target is no node of the graph is not drawn.</param>
    procedure AddNote(const pId, pText, pTarget: string);
    /// <summary>Adds every edge of a call tree (RCallTree): caller -> callee, sites counted per edge.</summary>
    /// <param name="pRoot">The tree root; it becomes the graph root when none is set.</param>
    /// <param name="pCalleeTree">True for a forward (callees) tree: the arrow runs parent -> child; False for a
    /// callers tree: child -> parent.</param>
    procedure AddCallTree(const pRoot: TRCallNode; pCalleeTree: Boolean);
    /// <summary>Groups nodes into a labelled ring (subgraph cluster), e.g. one strongly connected uses cycle.</summary>
    /// <param name="pCaption">The cluster label.</param>
    /// <param name="pIds">The member node IDs (added when missing).</param>
    procedure AddCluster(const pCaption: string; const pIds: TArray<string>);
    /// <summary>The word before the colour swatches of the legend; 'Units' unless the node "units" are something else (graph
    /// --communities names a swatch per community).</summary>
    property LegendTitle: string read FLegendTitle write FLegendTitle;
    /// <summary>The most nodes a drawing shows; 0 (the default) = all. Above it the nodes with the most references stay, and at
    /// most EDGES_PER_NODE times as many edges. The graph's own label says how many were left out.</summary>
    property NodeLimit: Integer read FNodeLimit write FNodeLimit;
    /// <summary>How to raise NodeLimit, for that label: `--node-limit N`.</summary>
    property LimitHint: string read FLimitHint write FLimitHint;
    /// <summary>The DOT text: header comment, graph defaults, nodes, clusters, edges, legend.</summary>
    /// <returns>The whole document, LF-free CRLF lines (sLineBreak).</returns>
    function Render: string;
    /// <summary>Render for a graph of any size: the same text, emitted node by node and edge by edge, so it is never
    /// one string.</summary>
    /// <param name="pEmit">Receives the pieces in document order.</param>
    /// <remarks>
    /// Repeatable: every call emits the same text (a TTextSource may run twice).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Graph.DoGraph (DRagLint.CLI.Graph.pas), DRagLint.Report.DotGraph.TDotGraph.Render (DRagLint.Report.DotGraph.pas)</para>
    /// <para>Calls: DotEscape, DotProvenanceName, DotShortLabel, DRagLint.Report.DotGraph.DotQuote, DRagLint.Report.DotGraph.DotShortNote, DRagLint.Report.DotGraph.HtmlEscape, DRagLint.Report.DotGraph.TDotGraph.KeptEdges, DRagLint.Report.DotGraph.TDotGraph.KeptNodes, DRagLint.Report.DotGraph.TDotGraph.RenderTo.EmitEdge, DRagLint.Report.DotGraph.TDotGraph.RenderTo.EmitNode (+20 more)</para>
    /// <para>Complexity: 18 (cyclomatic, outer body), 132 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Report.DotGraph.DotQuote"/>
    /// <seealso cref="DRagLint.Report.DotGraph.DotShortNote"/>
    /// <seealso cref="DRagLint.Report.DotGraph.HtmlEscape"/>
    /// <seealso cref="DRagLint.Report.DotGraph.TDotGraph.KeptEdges"/>
    /// <seealso cref="DRagLint.Report.DotGraph.TDotGraph.KeptNodes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure RenderTo(const pEmit: TTextEmit);
    /// <summary>The number of distinct (from, to) edges.</summary>
    /// <returns>The edge count after merging.</returns>
    function EdgeCount: Integer;
    /// <summary>Resolves the unit of a node added without one (the CLI passes a store lookup).</summary>
    property UnitOf: TDotUnitOf read FUnitOf write FUnitOf;
  end;

/// <summary>Quotes a DOT ID or string: wraps it in double quotes, escapes backslash and double quote.</summary>
/// <param name="pText">Any text.</param>
/// <returns>The quoted DOT string.</returns>
function DotQuote(const pText: string): string;

/// <summary>The first label line of a node: the qualified name without its unit prefix.</summary>
/// <param name="pId">The qualified name (DRagLint.FieldRepo.DfmWrite.TDfmDocument.InsertChild).</param>
/// <param name="pUnit">Its unit (DRagLint.FieldRepo.DfmWrite); '' = none.</param>
/// <returns>TDfmDocument.InsertChild; the ID unchanged when the unit is empty or not its prefix.</returns>
/// <summary>Maps an index confidence word to edge provenance and a score (1.69 CHART-CONF, GDK-3).</summary>
/// <param name="pConfidence">'' | 'certain' | 'exact' | 'resolved' | 'external' = EXTRACTED 1.0 (a resolved fact:
/// call_edges / dispatch_edges / classref_args 'certain', indirect_edges 'resolved', a find-callers Resolution
/// 'exact' or 'external', or an edge the caller drew from facts); 'ambiguous' = INFERRED 0.5 (the resolver kept
/// a guess among several candidates); 'name-only' = INFERRED 0.25 (matched by name alone); any other word =
/// INFERRED 0.5. Case-insensitive.</param>
/// <param name="pInferred">Out: True for INFERRED.</param>
/// <returns>The score in 0..1.</returns>
function DotEdgeConfidence(const pConfidence: string; out pInferred: Boolean): Double;

/// <summary>The provenance word of an edge.</summary>
/// <param name="pInferred">True for an inferred edge.</param>
/// <returns>'INFERRED' or 'EXTRACTED'.</returns>
function DotProvenanceName(pInferred: Boolean): string;

function DotShortLabel(const pId, pUnit: string): string;

implementation

uses
  System.Generics.Defaults,
  System.Math,
  System.SysUtils;

const
  /// <summary>Fill of a node without a unit.</summary>
  NEUTRAL_FILL = '#eeeeff';
  /// <summary>Border of the root node.</summary>
  ROOT_PEN = '#8b0000';
  /// <summary>Colour of a highlighted edge.</summary>
  HIGHLIGHT_INK = '#d62728';
  /// <summary>The unit palette (ColorBrewer Set3: light fills, black text stays readable).</summary>
  UNIT_PALETTE: array[0..11] of string = ('#8dd3c7', '#ffffb3', '#bebada', '#fb8072', '#80b1d3', '#fdb462',
    '#b3de69', '#fccde5', '#d9d9d9', '#bc80bd', '#ccebc5', '#ffed6f');
  /// <summary>A legend is drawn from this many distinct units on.</summary>
  LEGEND_MIN_UNITS = 2;
  /// <summary>A merged edge shows its count from this many on.</summary>
  COUNT_LABEL_MIN = 2;
  /// <summary>A drawing with a node limit shows at most this many edges per node of the limit.</summary>
  EDGES_PER_NODE = 3;
  /// <summary>Separates the two IDs of an edge key (cannot occur in a Pascal name).</summary>
  KEY_SEP = #1;
  /// <summary>The DOT line-break escape inside a label.</summary>
  DOT_NEWLINE = '\n';
  /// <summary>Score of an extracted edge (a resolved fact).</summary>
  SCORE_EXTRACTED = 1.0;
  /// <summary>Score of an ambiguous guess among several resolver candidates.</summary>
  SCORE_AMBIGUOUS = 0.5;
  /// <summary>Score of a match by name alone.</summary>
  SCORE_NAME_ONLY = 0.25;
  /// <summary>Ink of an inferred edge (lighter than the default #888888).</summary>
  INFERRED_INK = '#bbbbbb';
  /// <summary>Label ink of an inferred edge.</summary>
  INFERRED_FONT = '#999999';

/// <summary>Escapes backslash and double quote for a DOT string body (no quotes added).</summary>
function DotEscape(const pText: string): string;
begin
  Result:= pText.Replace('\', '\\').Replace('"', '\"');
end;

/// <summary>Escapes &amp;, &lt; and &gt; for an HTML-like DOT label.</summary>
function HtmlEscape(const pText: string): string;
begin
  Result:= pText.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;');
end;

function DotQuote(const pText: string): string;
begin
  Result:= '"' + DotEscape(pText) + '"';
end;

const
  NOTE_BOX_MAX = 60;
  NOTE_ELLIPSIS = '...';

{ The text of a note box: the first NOTE_BOX_MAX characters. }
function DotShortNote(const pText: string): string;
begin
  Result:= if Length(pText) > NOTE_BOX_MAX then Copy(pText, 1, NOTE_BOX_MAX - Length(NOTE_ELLIPSIS)) + NOTE_ELLIPSIS else pText;
end;

function DotShortLabel(const pId, pUnit: string): string;
begin
  Result:= pId;
  if (pUnit <> '') and (Length(pId) > Length(pUnit) + 1) and pId.StartsWith(pUnit + '.', True) then
    Result:= pId.Substring(Length(pUnit) + 1);
end;

function DotEdgeConfidence(const pConfidence: string; out pInferred: Boolean): Double;
begin
  if (pConfidence = '') or SameText(pConfidence, 'certain') or SameText(pConfidence, 'exact')
    or SameText(pConfidence, 'resolved') or SameText(pConfidence, 'external') then
  begin
    pInferred:= False;
    Exit(SCORE_EXTRACTED);
  end;
  pInferred:= True;
  Result:= if SameText(pConfidence, 'name-only') then SCORE_NAME_ONLY else SCORE_AMBIGUOUS;
end;

function DotProvenanceName(pInferred: Boolean): string;
begin
  Result:= if pInferred then 'INFERRED' else 'EXTRACTED';
end;

{ TDotGraph }

constructor TDotGraph.Create(const pName: string; const pRankDir: string);
begin
  inherited Create;
  FName:= pName;
  FRankDir:= pRankDir;
  FNodes:= TList<TDotNode>.Create;
  FNodeIndex:= TDictionary<string, Integer>.Create;
  FEdges:= TList<TDotEdge>.Create;
  FEdgeIndex:= TDictionary<string, Integer>.Create;
  FSites:= TDictionary<string, Boolean>.Create;
  FUnits:= TList<string>.Create;
  FLegendTitle:= 'Units';
  FClusters:= TList<TDotCluster>.Create;
  FNotes:= TList<TArray<string>>.Create;
end;

destructor TDotGraph.Destroy;
begin
  FNotes.Free;
  FClusters.Free;
  FUnits.Free;
  FSites.Free;
  FEdgeIndex.Free;
  FEdges.Free;
  FNodeIndex.Free;
  FNodes.Free;
  inherited;
end;

function TDotGraph.EnsureNode(const pId: string): Integer;
var
  N: TDotNode;
begin
  if FNodeIndex.TryGetValue(pId, Result) then Exit;
  N:= Default(TDotNode);
  N.Id:= pId;
  Result:= Integer(FNodes.Add(N)); // an in-memory list index, far below 2^31  // dl:ok nativeint-truncation@1d68 -- the count or index of a list in memory, far below 2^31
  FNodeIndex.Add(pId, Result);
end;

procedure TDotGraph.AddNode(const pId, pUnit, pCaption: string);
var
  Ix: Integer;
  N: TDotNode;
  U: string;
begin
  Ix:= EnsureNode(pId);
  N:= FNodes[Ix];
  if N.UnitName = '' then
  begin
    U:= pUnit;
    if (U = '') and Assigned(FUnitOf) then U:= FUnitOf(pId);
    N.UnitName:= U;
  end;
  if (N.Caption = '') and (pCaption <> '') then N.Caption:= pCaption;
  FNodes[Ix]:= N;
  if (N.UnitName <> '') and not FUnits.Contains(N.UnitName) then FUnits.Add(N.UnitName);
end;

procedure TDotGraph.SetRoot(const pId: string);
begin
  AddNode(pId);
  FRootId:= pId;
end;

function TDotGraph.EnsureEdge(const pFrom, pTo: string): Integer;
var
  E: TDotEdge;
  Key: string;
begin
  AddNode(pFrom);
  AddNode(pTo);
  Key:= pFrom + KEY_SEP + pTo;
  if FEdgeIndex.TryGetValue(Key, Result) then Exit;
  E:= Default(TDotEdge);
  E.FromId:= pFrom;
  E.ToId:= pTo;
  Result:= Integer(FEdges.Add(E)); // an in-memory list index, far below 2^31  // dl:ok nativeint-truncation@a517 -- the count or index of a list in memory, far below 2^31
  FEdgeIndex.Add(Key, Result);
end;

procedure TDotGraph.AddEdge(const pFrom, pTo, pSite, pText: string; pHighlight: Boolean; const pConfidence: string);
var
  Ix: Integer;
  E: TDotEdge;
  SiteKey: string;
  Score: Double;
  Inferred: Boolean;
begin
  Ix:= EnsureEdge(pFrom, pTo);
  E:= FEdges[Ix];
  if pSite <> '' then
  begin
    SiteKey:= pFrom + KEY_SEP + pTo + KEY_SEP + pSite;
    if not FSites.ContainsKey(SiteKey) then
    begin
      FSites.Add(SiteKey, True);
      Inc(E.Weight);
    end;
  end;
  if E.Weight = 0 then E.Weight:= 1;  { a pair without sites counts once }
  if (E.Text = '') and (pText <> '') then E.Text:= pText;
  E.Highlight:= E.Highlight or pHighlight;
  Score:= DotEdgeConfidence(pConfidence, Inferred);
  if not Inferred then E.Extracted:= True;
  if Score > E.Score then E.Score:= Score;
  FEdges[Ix]:= E;
end;

procedure TDotGraph.AddNote(const pId, pText, pTarget: string);
begin
  FNotes.Add([pId, pText, pTarget]);
end;

procedure TDotGraph.AddWeightedEdge(const pFrom, pTo: string; pWeight: Integer; const pConfidence: string);
var
  Ix: Integer;
  E: TDotEdge;
  Inferred: Boolean;
begin
  Ix:= EnsureEdge(pFrom, pTo);
  E:= FEdges[Ix];
  E.Weight:= if pWeight < 1 then 1 else pWeight;
  E.Score:= DotEdgeConfidence(pConfidence, Inferred);
  E.Extracted:= not Inferred;
  FEdges[Ix]:= E;
end;

{ the condition of a call for its line in the picture: '' as soon as one call between the same two routines always runs }
function ConditionOfEdge(const pParent, pKid: TRCallNode): string;
begin
  Result:= DotShortNote(pKid.Only);
  for var Other in pParent.Callers do
    if (Other.QName = pKid.QName) and (Other.Only = '') then
      Exit('');
end;

procedure TDotGraph.AddTree(const pNode: TRCallNode; pCalleeTree: Boolean);
var
  Kid: TRCallNode;
begin
  for Kid in pNode.Callers do
  begin
    if pCalleeTree then AddEdge(pNode.QName, Kid.QName, Kid.Site, ConditionOfEdge(pNode, Kid), False, Kid.Confidence)
    else AddEdge(Kid.QName, pNode.QName, Kid.Site, ConditionOfEdge(pNode, Kid), False, Kid.Confidence);
    if not Kid.Cycle then AddTree(Kid, pCalleeTree);
  end;
end;

procedure TDotGraph.AddCallTree(const pRoot: TRCallNode; pCalleeTree: Boolean);
begin
  if FRootId = '' then SetRoot(pRoot.QName) else AddNode(pRoot.QName);
  AddTree(pRoot, pCalleeTree);
end;

procedure TDotGraph.AddCluster(const pCaption: string; const pIds: TArray<string>);
var
  C: TDotCluster;
  Id: string;
begin
  for Id in pIds do AddNode(Id);
  C.Caption:= pCaption;
  C.Ids:= Copy(pIds);
  FClusters.Add(C);
end;

function TDotGraph.UnitColour(const pUnit: string): string;
var
  Ix: Integer;
begin
  Ix:= Integer(FUnits.IndexOf(pUnit)); // an in-memory list index, far below 2^31  // dl:ok nativeint-truncation@f72e -- the count or index of a list in memory, far below 2^31
  Result:= if Ix < 0 then NEUTRAL_FILL else UNIT_PALETTE[Ix mod Length(UNIT_PALETTE)];
end;

function TDotGraph.EdgeCount: Integer;
begin
  Result:= Integer(FEdges.Count); // an in-memory list, far below 2^31  // dl:ok nativeint-truncation@336a -- the count or index of a list in memory, far below 2^31
end;

function TDotGraph.Render: string;
var
  Doc: TStringBuilder;
begin
  Doc:= TStringBuilder.Create;
  try
    RenderTo(procedure(const pPiece: string)
      begin
        Doc.Append(pPiece);
      end);
    Result:= Doc.ToString;
  finally
    Doc.Free;
  end;
end;

{ The ids that are drawn: all of them, or the FNodeLimit with the most references. A reference the index can vouch for
  counts before any number of matches by name; the root always stays. The caller frees the result. }
function TDotGraph.KeptNodes: TDictionary<string, Boolean>;
const
  SURE = Int64(1) shl 32;
begin
  Result:= TDictionary<string, Boolean>.Create;
  if (FNodeLimit <= 0) or (FNodes.Count <= FNodeLimit) then
  begin
    for var N in FNodes do Result.Add(N.Id, True);
    Exit;
  end;
  var Score: TDictionary<string, Int64>:= TDictionary<string, Int64>.Create;
  try
    for var N in FNodes do Score.Add(N.Id, if N.Id = FRootId then High(Int64) div 2 else 0);
    for var E in FEdges do
    begin
      var Points: Int64:= if E.Extracted then E.Weight * SURE else E.Weight;
      Score[E.FromId]:= Score[E.FromId] + Points;
      Score[E.ToId]:= Score[E.ToId] + Points;
    end;
    var Order: TArray<string>:= Score.Keys.ToArray;
    TArray.Sort<string>(Order, TComparer<string>.Construct(
      function(const A, B: string): Integer
      begin
        Result:= CompareValue(Score[B], Score[A]);
        if Result = 0 then Result:= CompareText(A, B);
        if Result = 0 then Result:= CompareStr(A, B);
      end));
    for var I: Integer:= 0 to FNodeLimit - 1 do Result.Add(Order[I], True);
  finally
    Score.Free;
  end;
end;

{ The edges between drawn nodes, in their order; with a limit only the heaviest. }
function TDotGraph.KeptEdges(pNodes: TDictionary<string, Boolean>): TArray<TDotEdge>;
begin
  var Between: TList<Integer>:= TList<Integer>.Create;
  try
    for var I: Integer:= 0 to FEdges.Count - 1 do
      if pNodes.ContainsKey(FEdges[I].FromId) and pNodes.ContainsKey(FEdges[I].ToId) then Between.Add(I);
    if (FNodeLimit > 0) and (Between.Count > FNodeLimit * EDGES_PER_NODE) then
    begin
      Between.Sort(TComparer<Integer>.Construct(
        function(const A, B: Integer): Integer
        begin
          Result:= Ord(FEdges[B].Highlight) - Ord(FEdges[A].Highlight);
          if Result = 0 then Result:= Ord(FEdges[B].Extracted) - Ord(FEdges[A].Extracted);
          if Result = 0 then Result:= CompareValue(FEdges[B].Weight, FEdges[A].Weight);
          if Result = 0 then Result:= A - B;
        end));
      Between.Count:= FNodeLimit * EDGES_PER_NODE;
      Between.Sort;
    end;
    SetLength(Result, Between.Count);
    for var I: Integer:= 0 to High(Result) do Result[I]:= FEdges[Between[I]];
  finally
    Between.Free;
  end;
end;

procedure TDotGraph.RenderTo(const pEmit: TTextEmit);
var
  Sb: TStringBuilder; { the piece being made }

  procedure EmitPiece;
  begin
    pEmit(Sb.ToString);
    Sb.Clear;
  end;

  function ScoreText(pScore: Double): string;
  begin
    Result:= FormatFloat('0.00', pScore, TFormatSettings.Invariant);
  end;

  procedure EmitNode(const pNode: TDotNode);
  var
    Caption, Lbl, Attrs: string;
  begin
    Caption:= if pNode.Caption <> '' then pNode.Caption else DotShortLabel(pNode.Id, pNode.UnitName);
    { escape each line, then join with the DOT line break, so the \n is not escaped itself }
    Lbl:= DotEscape(Caption);
    if (pNode.UnitName <> '') and not SameText(Caption, pNode.UnitName) then
      Lbl:= Lbl + DOT_NEWLINE + DotEscape(pNode.UnitName);
    Lbl:= '"' + Lbl + '"';
    Attrs:= Format('label=%s, tooltip=%s, fillcolor="%s"', [Lbl, DotQuote(pNode.Id), UnitColour(pNode.UnitName)]);
    if pNode.Id = FRootId then Attrs:= Attrs + Format(', color="%s", penwidth=3, style="rounded,filled,bold"', [ROOT_PEN]);
    Sb.Append('  ').Append(DotQuote(pNode.Id)).Append(' [').Append(Attrs).AppendLine('];');
    EmitPiece;
  end;

  procedure EmitEdge(const pEdge: TDotEdge);
  var
    Text: string;
    Attrs: TList<string>;
  begin
    Text:= pEdge.Text;
    if pEdge.Weight >= COUNT_LABEL_MIN then Text:= (Text + ' x' + IntToStr(pEdge.Weight)).TrimLeft;
    if not pEdge.Extracted then Text:= (Text + ' inferred ' + ScoreText(pEdge.Score)).TrimLeft;
    Attrs:= TList<string>.Create;
    try
      if Text <> '' then Attrs.Add('label=' + DotQuote(Text));
      if pEdge.Weight >= COUNT_LABEL_MIN then Attrs.Add('weight=' + IntToStr(pEdge.Weight));
      if pEdge.Highlight then
        Attrs.Add(Format('color="%s", penwidth=2.5, style=%s',
          [HIGHLIGHT_INK, if pEdge.Extracted then 'bold' else '"dashed,bold"']))
      else if not pEdge.Extracted then
        Attrs.Add(Format('style=dashed, color="%s", fontcolor="%s"', [INFERRED_INK, INFERRED_FONT]));
      if not pEdge.Extracted then
        Attrs.Add(Format('tooltip="%s %s (name-only / heuristic)"',
          [DotProvenanceName(True), ScoreText(pEdge.Score)]));
      Sb.Append('  ').Append(DotQuote(pEdge.FromId)).Append(' -> ').Append(DotQuote(pEdge.ToId));
      if Attrs.Count > 0 then Sb.Append(' [').Append(string.Join(', ', Attrs.ToArray)).Append(']');
      Sb.AppendLine(';');
      EmitPiece;
    finally
      Attrs.Free;
    end;
  end;

var
  RootIx, I: Integer;
  E: TDotEdge;
  AnyInferred: Boolean;
  C: TDotCluster;
  Id: string;
  Nodes: TDictionary<string, Boolean>;
  Edges: TArray<TDotEdge>;
  LeftOut: string;
begin
  Nodes:= nil;
  Sb:= TStringBuilder.Create;
  try
    Nodes:= KeptNodes;
    Edges:= KeptEdges(Nodes);
    LeftOut:= if (Nodes.Count = FNodes.Count) and (Length(Edges) = FEdges.Count) then ''
      else Format('%d of %d boxes and %d of %d arrows drawn: the ones with the most references. %s',
        [Nodes.Count, FNodes.Count, Length(Edges), FEdges.Count, FLimitHint]).TrimRight;
    Sb.AppendLine('// Generated by drag-lint (shared report DOT writer: merged edges, unit colours, root highlighted)');
    Sb.Append('digraph ').Append(FName).AppendLine(' {');
    Sb.Append('  rankdir=').Append(FRankDir).AppendLine(';');
    Sb.AppendLine('  node [shape=box, style="rounded,filled", fontname="Segoe UI", fontsize=10];');
    Sb.AppendLine('  edge [color="#888888", fontname="Segoe UI", fontsize=9, tooltip="EXTRACTED 1.00 (resolved in the index)"];');
    RootIx:= if FRootId = '' then -1 else FNodeIndex[FRootId]; // SetRoot adds the node, nothing removes one  // dl:ok dictionary-get-without-check@1b6f -- SetRoot adds the node together with FRootId and nothing removes one
    if RootIx >= 0 then EmitNode(FNodes[RootIx]);
    for I:= 0 to FNodes.Count - 1 do
      if (I <> RootIx) and Nodes.ContainsKey(FNodes[I].Id) then EmitNode(FNodes[I]);
    for I:= 0 to FClusters.Count - 1 do
    begin
      C:= FClusters[I];
      Sb.AppendFormat('  subgraph cluster_ring_%d {', [I + 1]).AppendLine;
      Sb.Append('    label=').Append(DotQuote(C.Caption)).AppendLine(';');
      Sb.AppendLine('    style="rounded,dashed"; color="#999999";');
      for Id in C.Ids do
        if Nodes.ContainsKey(Id) then Sb.Append('    ').Append(DotQuote(Id)).AppendLine(';');
      Sb.AppendLine('  }');
    end;
    for E in Edges do EmitEdge(E);
    for var Note: TArray<string> in FNotes do
      if Nodes.ContainsKey(Note[2]) then
      begin
        Sb.Append('  ').Append(DotQuote('note:' + Note[0])).Append(' [shape=note, style=filled, fillcolor="#FFF8C4", fontsize=9, label=')
          .Append(DotQuote(DotShortNote(Note[1]))).Append(', tooltip=').Append(DotQuote(Note[1])).AppendLine('];');
        Sb.Append('  ').Append(DotQuote('note:' + Note[0])).Append(' -> ').Append(DotQuote(Note[2]))
          .AppendLine(' [style=dotted, arrowhead=none, color="#C9A800"];');
      end;
    AnyInferred:= False;
    for E in Edges do AnyInferred:= AnyInferred or not E.Extracted;
    if (FUnits.Count >= LEGEND_MIN_UNITS) or AnyInferred or (LeftOut <> '') then
    begin
      { owner 2026-12-13: the legend is ONE compact row at the bottom -- the graph's own HTML-like label (labelloc=b);
        a cluster would be laid out beside the graph (rank=sink is the RIGHT edge of an LR layout) }
      Sb.AppendLine('  labelloc="b"; labeljust="l"; fontsize=9;');
      Sb.Append('  label=<<TABLE BORDER="0" CELLBORDER="1" CELLSPACING="3" CELLPADDING="3"><TR>');
      if FUnits.Count >= LEGEND_MIN_UNITS then
      begin
        Sb.Append('<TD BORDER="0">' + HtmlEscape(FLegendTitle) + ':</TD>');
        for var UnitName in FUnits do
          Sb.AppendFormat('<TD BGCOLOR="%s">%s</TD>', [UnitColour(UnitName), HtmlEscape(UnitName)]);
      end;
      if AnyInferred then
        Sb.Append('<TD BORDER="0">Edges:</TD><TD>solid = extracted (resolved in the index)</TD>')
          .Append('<TD>dashed = inferred N (name-only / heuristic; N = confidence)</TD>');
      if LeftOut <> '' then Sb.Append('<TD BGCOLOR="#FFF8C4">' + HtmlEscape(LeftOut) + '</TD>');
      Sb.AppendLine('</TR></TABLE>>;');
    end;
    Sb.AppendLine('}');
    EmitPiece;
  finally
    Nodes.Free;
    Sb.Free;
  end;
end;

end.
