unit DRagLint.CLI.CallGraph;

// ---------------------------------------------------------------------------
// The call-graph verbs: dump-call-edges, find-callees, ambiguous-calls, call-path, call-graph,
// reverse-calltree and butterfly. Moved verbatim out of DRagLint.CLI (lane v1511 SPLIT, T07).
// ---------------------------------------------------------------------------

interface

uses
  DRagLint.CLI.Common;

/// <summary>v14 (D5): drag-lint dump-call-edges --db PATH -- diagnostic dump of
/// every resolved call edge in the index, one per line, as
/// ref_id|target_qname|confidence. target_qname is the resolved target symbol's
/// qualified name (empty when the symbol is missing). Used to verify the
/// ResolveCallTargets pass populates call_edges with the right resolutions.</summary>
/// <param name="AArgs">Parsed CLI args; DbPath is the index to dump.</param>
/// <returns>0 on success, 2 on usage error / missing or stale db.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: DRagLint.CLI.Common.OpenReadOnlyStore, DRagLint.Core.Interfaces.ISymbolStore.DumpAllCallEdges, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, System.SysUtils.FileExists, System.SysUtils.Format/2, Writeln</para>
/// <para>Returns: 2; 0</para>
/// <seealso cref="DRagLint.CLI.Common.OpenReadOnlyStore"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.DumpAllCallEdges"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
/// <seealso cref="System.SysUtils.FileExists"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DoDumpCallEdges(const AArgs: TArgs): Integer;

/// <summary>The library index find-callees opens beside the project index (item 4).</summary>
/// <param name="AArgs">Parsed args: DbPaths (a second --db) and LibraryDbs (--library-db).</param>
/// <param name="AProjectDb">In: --db (first). Out: the project DB, unchanged unless a
/// manifest-classified library was named first.</param>
/// <returns>An explicit --library-db (never 'none'), else a second --db that is not the
/// project DB, else ''. Existence is not checked here; the caller degrades to "not open".</returns>
/// <remarks>
/// Never reads the manifest to GUESS a library: opening one nobody named would make
/// the answer depend on a machine-level setting (the 2026-10-25 no-attach ruling).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CallGraph.DoFindCallees (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.OtherVerbs.DoContext (DRagLint.CLI.OtherVerbs.pas)</para>
/// <para>Calls: DRagLint.CLI.Common.SplitConsumerDbs, System.SysUtils.ExpandFileName, System.SysUtils.SameText/2</para>
/// <para>Returns: ''; Lib; AArgs.LibraryDbs[0]</para>
/// <para>Mutates: AProjectDb (var)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.Common.SplitConsumerDbs"/>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FindCalleesLibraryDb(const AArgs: TArgs; var AProjectDb: string): string;

/// <summary>v14 (D5 T9): drag-lint find-callees --qname X [--json] --db PATH
/// [--db LIBRARY | --library-db LIBRARY] --
/// the mirror of find-callers --resolved: every RESOLVED outgoing call made
/// from inside routine X's body (via call_edges), rendered as the target's
/// qualified name + confidence. X is resolved via FindSymbolsByQualifiedName;
/// an overloaded/duplicate qname is handled by unioning the callees of every
/// matching symbol. A routine with no resolved outgoing calls prints "0
/// callee(s)" (text) / an empty array (json) -- a valid, non-error answer.
/// Item 4: library-bound callees follow the resolved ones, marked "(library"
/// in text and {"external": true, "via": "edge"|"oracle"} in json; with no
/// library open the text ends "M external (library not open)" for the sites a
/// library could bind.</summary>
/// <param name="AArgs">Parsed CLI args; QName is the calling routine, DbPath the index.</param>
/// <returns>0 when --qname resolved and at least one callee (resolved or external) was found;
/// 1 if --qname does not resolve to any symbol OR it calls nothing (GitHub #17, 1.52 -- an empty
/// answer, as query find-callers); 2 on usage error / missing or stale db.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: Default, DRagLint.CLI.CallGraph.EmitExternalCallees, DRagLint.CLI.CallGraph.FindCalleesLibraryDb, DRagLint.CLI.CallGraph.RoutinesOfBareName, DRagLint.CLI.Common.OpenReadOnlyStore, DRagLint.CLI.Common.ReportNotFound, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName, DRagLint.Core.Interfaces.ISymbolStore.GetCallEdgesFromSymbol, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Core.Interfaces.ISymbolStore.GetReferencesFromFile (+17 more)</para>
/// <para>Returns: 2; 1; if (Total = 0) and (Ext.Listed = 0) and (Ext.NotOpen = 0) then 1</para>
/// <para>Complexity: 31 (cyclomatic, outer body), 109 lines (full implementation)</para>
/// <seealso cref="DRagLint.CLI.CallGraph.EmitExternalCallees"/>
/// <seealso cref="DRagLint.CLI.CallGraph.FindCalleesLibraryDb"/>
/// <seealso cref="DRagLint.CLI.CallGraph.RoutinesOfBareName"/>
/// <seealso cref="DRagLint.CLI.Common.OpenReadOnlyStore"/>
/// <seealso cref="DRagLint.CLI.Common.ReportNotFound"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DoFindCallees(const AArgs: TArgs): Integer;

/// <summary>v14 (D5 T9): drag-lint ambiguous-calls [--qname X|--file F] [--json]
/// --db PATH -- the resolver-coverage diagnostic. Lists call sites that name a
/// known routine/method but that the resolver did NOT pin to a single certain
/// target (confidence='ambiguous' in call_edges, or no call_edges row at all --
/// untypable receiver). Optionally scoped to --qname (the enclosing routine's
/// qualified name) or --file (a source file); with neither, it lists every
/// ambiguous/unverified call site in the whole DB (the global coverage view --
/// can be large; scoping is recommended). An empty result is a VALID "fully
/// resolved" answer, not an error.</summary>
/// <param name="AArgs">Parsed CLI args; QName and/or InFile (--file/--in) scope
/// the query, DbPath is the index.</param>
/// <returns>0 whenever the store opened OK, regardless of result count (empty
/// is a valid answer); 2 on usage error / missing or stale db.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: DRagLint.CLI.Common.OpenReadOnlyStore, DRagLint.Core.Interfaces.ISymbolStore.GetAmbiguousCalls, DRagLint.Core.JsonFile.JsonDocText, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0, System.SysUtils.FileExists, System.SysUtils.Format/2, Writeln</para>
/// <para>Returns: 2; 0</para>
/// <seealso cref="DRagLint.CLI.Common.OpenReadOnlyStore"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetAmbiguousCalls"/>
/// <seealso cref="DRagLint.Core.JsonFile.JsonDocText"/>
/// <seealso cref="System.JSON.TJSONArray.AddElement"/>
/// <seealso cref="System.JSON.TJSONArray.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DoAmbiguousCalls(const AArgs: TArgs): Integer;

/// <summary>v14 (D5 T11): drag-lint call-path --from A --to B [--max-depth N]
/// [--json] --db PATH -- prints the SHORTEST resolved call path A -&gt; ... -&gt;
/// B over the resolved call_edges (does A eventually call B, and by what
/// route). A and B are resolved via ResolveEndpointIds (bare name or qname).
/// Traversal is a breadth-first search over the CALLEES direction
/// (GetCallEdgesFromSymbol -&gt; TargetSymbolId), starting from every id A
/// resolves to, stopping at the first id B resolves to. A VISITED set guards
/// cycles (a node is never revisited) and the search is additionally bounded by
/// --max-depth (default 20). BFS yields the shortest path; it is rebuilt from a
/// child-&gt;parent map. "No path within the cap" is a VALID answer (exit 1 +
/// "no path from A to B" / json found:false), NOT an error. Traverses within a
/// single DB -- ids are per-DB, so a path that would span indexes is out of
/// scope.</summary>
/// <param name="AArgs">Parsed CLI args; CallFrom is A, RenameTo (--to) is B,
/// MaxDepth the cap, DbPath the index.</param>
/// <returns>0 when a path was found and printed; 1 when both endpoints resolved
/// but no path exists within --max-depth; 2 on usage error / missing or
/// unreadable db (store-open failure) / an endpoint that resolves to no
/// symbol.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: DRagLint.CLI.CallGraph.ResolveEndpointIds, DRagLint.CLI.Common.OpenReadOnlyStore, DRagLint.CLI.Common.ReportNotFound, DRagLint.CLI.PathConditions.ConditionsOnPath, DRagLint.CLI.PathConditions.PathConditionsJson, DRagLint.CLI.PathConditions.TPathCondition.Line, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Core.JsonFile.JsonDocText, DRagLint.Query.CallPath.FindShortestCallPath, System.Generics.Collections.TList.Add (+14 more)</para>
/// <para>Returns: 2; 1; 0</para>
/// <para>Complexity: 11 (cyclomatic, outer body), 84 lines (full implementation)</para>
/// <seealso cref="DRagLint.CLI.CallGraph.ResolveEndpointIds"/>
/// <seealso cref="DRagLint.CLI.Common.OpenReadOnlyStore"/>
/// <seealso cref="DRagLint.CLI.Common.ReportNotFound"/>
/// <seealso cref="DRagLint.CLI.PathConditions.ConditionsOnPath"/>
/// <seealso cref="DRagLint.CLI.PathConditions.PathConditionsJson"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DoCallPath(const AArgs: TArgs): Integer;

/// <summary>2.1 G09: drag-lint call-path --from UnitA --to UnitB --uses [--max-depth N] [--json] --db PATH -- the
/// shortest chain of `uses` entries from unit A to unit B (why does A depend on B): one line per hop with the
/// section (interface or implementation) and the file:line of the entry; at equal length an interface entry wins.</summary>
/// <param name="AArgs">Parsed CLI args; CallFrom is unit A, RenameTo (--to) is unit B, MaxDepth the cap (default 20),
/// AsJson selects {found, hops[{from,to,section,file,line}]}.</param>
/// <returns>0 when a chain was printed (or A is B); 1 when no chain exists within the cap; 2 on a usage error, a
/// missing or unreadable db, or a unit that is not in the index.</returns>
/// <remarks>Only units whose file is in the index are nodes; a library unit is not an endpoint of a project DB.</remarks>
function DoUsesPath(const AArgs: TArgs): Integer;
/// <summary>v14 (D5 T11): drag-lint callgraph --qname X [--direction
/// callers|callees] [--depth N] [--json] --db PATH -- prints the N-deep
/// resolved call tree rooted at X, over the resolved call_edges. --direction
/// callees (default) follows outgoing calls; callers follows resolved callers.
/// The tree is bounded by BOTH --depth (default 3) AND a global-visited set
/// that guards cycles: a recursive call graph WILL contain cycles (A calls B
/// calls A), and each node is expanded at most once -- a re-encounter prints
/// "&lt;qname&gt; (cycle)" (text) / cycle:true (json) and does not recurse, so
/// the traversal provably terminates. Renders an indented text tree (2 spaces
/// per level) or a nested {qname, children:[...]} JSON object. Traverses within
/// a single DB (ids are per-DB).</summary>
/// <param name="AArgs">Parsed CLI args; QName is the root, Direction the
/// direction, Depth the tree depth, DbPath the index.</param>
/// <returns>0 when the store opened OK and --qname resolved to at least one
/// symbol; 1 if --qname does not resolve to any symbol; 2 on usage error /
/// missing or unreadable db (store-open failure) / a bad --direction
/// value.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: Default, DRagLint.Charts.CallCond.TCallConditions.Create, DRagLint.Charts.Index.TChartsIndex.Create, DRagLint.CLI.CallGraph.BuildCallGraphJson, DRagLint.CLI.CallGraph.RenderCallGraphText, DRagLint.CLI.CallGraph.ResolveEndpointIds, DRagLint.CLI.Common.AddStalenessPairs, DRagLint.CLI.Common.OpenReadOnlyStore, DRagLint.CLI.Common.ReportNotFound, DRagLint.Core.JsonFile.JsonDocText (+11 more)</para>
/// <para>Returns: 2; 1; 0</para>
/// <para>Complexity: 16 (cyclomatic, outer body), 86 lines (full implementation)</para>
/// <seealso cref="DRagLint.Charts.CallCond.TCallConditions.Create"/>
/// <seealso cref="DRagLint.Charts.Index.TChartsIndex.Create"/>
/// <seealso cref="DRagLint.CLI.CallGraph.BuildCallGraphJson"/>
/// <seealso cref="DRagLint.CLI.CallGraph.RenderCallGraphText"/>
/// <seealso cref="DRagLint.CLI.CallGraph.ResolveEndpointIds"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DoCallGraph(const AArgs: TArgs): Integer;

/// <summary>drag-lint reverse-calltree --qname X [--direction callers|callees] [--depth N]
/// [--format text|json|dot|mermaid] [--json] --db PATH ... -- the N-deep call tree rooted
/// at X, with call sites (unit:line) and cycle markers. --direction callers (default,
/// back-compat with the original REVERSE tree) walks UPWARD via BuildReverseCallTree
/// (FindResolvedCallers): who calls X, who calls them. --direction callees walks
/// DOWNWARD via BuildForwardCallTree (GetCallEdgesFromSymbol): what X calls, what those
/// call. AArgs.Direction is shared with the callgraph verb, whose parser default is
/// empty (per-verb default applied locally, NOT a shared literal -- see ParseArgs);
/// an empty/absent/invalid --direction here resolves to 'callers', never callgraph's
/// 'callees' default. Both directions emit the SAME schema reverse-calltree/1 (root/
/// summary, per-node qname/site/file/line/cycle under the "callers" JSON key regardless
/// of direction). Text is an indented tree (2 spaces/level); --format dot|mermaid emit
/// a chart. With multiple --db, the first DB that resolves the qname is used (ids are
/// per-DB).</summary>
/// <param name="AArgs">QName=root, Direction=callers|callees (default callers),
/// Depth=tree depth (default 3), Format/AsJson=output, DbPath/DbPaths=index(es).</param>
/// <returns>0 ok; 1 qname unresolved in every DB; 2 usage error / no readable db (an explicit --db that is missing or stale is exit 2).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: BuildSummaryJson, CharInSet, DRagLint.CLI.CallGraph.CallTreeListDot, DRagLint.CLI.CallGraph.DoReverseCallTree.BuildTreeJson, DRagLint.CLI.CallGraph.DoReverseCallTree.EmitRendering, DRagLint.CLI.CallGraph.DoReverseCallTree.RenderNodeChart, DRagLint.CLI.CallGraph.MarkConditions, DRagLint.CLI.CallGraph.RenderNodeText, DRagLint.CLI.CallGraph.ResolveEndpointIds, DRagLint.CLI.Common.AddStalenessPairs (+34 more)</para>
/// <para>Returns: 2; 1; RenderCode</para>
/// <para>Complexity: 30 (cyclomatic, outer body), 230 lines (full implementation)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.CallGraph.CallTreeListDot"/>
/// <seealso cref="DRagLint.CLI.CallGraph.DoReverseCallTree.BuildTreeJson"/>
/// <seealso cref="DRagLint.CLI.CallGraph.DoReverseCallTree.EmitRendering"/>
/// <seealso cref="DRagLint.CLI.CallGraph.DoReverseCallTree.RenderNodeChart"/>
/// <seealso cref="DRagLint.CLI.CallGraph.MarkConditions"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DoReverseCallTree(const AArgs: TArgs): Integer;

/// <summary>drag-lint butterfly --qname X [--depth N] [--format dot|mermaid|text|json]
/// [--output F] --db PATH [--db ...] -- Track 5.3 slice (Batch H2): composes a
/// symbol's CALLERS (upward wing, via BuildReverseCallTree) and CALLEES (downward
/// wing, via BuildForwardCallTree) into one "butterfly" chart, the static-export
/// counterpart to the in-IDE butterfly tab (Batch F). No new engine -- both trees
/// are the shipped TRCallTree/TRCallNode shape from DRagLint.Report.RCallTree;
/// composition works because both trees share the same root qname, so a chart
/// renderer that dedupes nodes by qname naturally attaches both wings to one
/// center node. Multi-db root resolution mirrors DoReverseCallTree exactly: the
/// first db whose ResolveEndpointIds(qname) is non-empty wins. --depth applies to
/// BOTH wings. dot/mermaid: callers render `caller -> X` (existing reverse-tree
/// orientation); callees render `X -> callee` (the REVERSED orientation, via the
/// AReverseEdges parameter added to the local RenderNodeChart). Root node is
/// styled distinctly in dot output (bold, `#ffd` fill) so the chart's center is
/// obvious. text: two headed sections (CALLERS upward / CALLEES downward), each
/// via RenderNodeText. json: schema "butterfly/1" wrapping the two full
/// reverse-calltree/1 tree objects under "callers"/"callees". Read-only.</summary>
/// <param name="AArgs">QName=root (required), Depth=tree depth for both wings
/// (default 3, &lt;0 clamped to 0), Format/AsJson=output (default dot),
/// Output=optional file path (else stdout), DbPath/DbPaths=index(es).</param>
/// <returns>0 ok (even with zero callers and/or zero callees -- still a valid
/// 1-node chart); 1 qname unresolved in every DB, or a bare name of routines with different qualified names; 2 usage error / no readable db (an explicit --db that is missing or stale is exit 2).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: BuildSummaryJson, CharInSet, DRagLint.CLI.CallGraph.CallTreesDot, DRagLint.CLI.CallGraph.DoButterfly.BuildTreeJson, DRagLint.CLI.CallGraph.DoButterfly.RenderNodeChart, DRagLint.CLI.CallGraph.MarkConditions, DRagLint.CLI.CallGraph.RenderNodeText, DRagLint.CLI.CallGraph.ResolveEndpointIds, DRagLint.CLI.CallGraph.RoutinesFirst, DRagLint.CLI.Common.AddStalenessPairs (+27 more)</para>
/// <para>Returns: 2; 1; RenderCode</para>
/// <para>Complexity: 27 (cyclomatic, outer body), 215 lines (full implementation)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.CallGraph.CallTreesDot"/>
/// <seealso cref="DRagLint.CLI.CallGraph.DoButterfly.BuildTreeJson"/>
/// <seealso cref="DRagLint.CLI.CallGraph.DoButterfly.RenderNodeChart"/>
/// <seealso cref="DRagLint.CLI.CallGraph.MarkConditions"/>
/// <seealso cref="DRagLint.CLI.CallGraph.RenderNodeText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DoButterfly(const AArgs: TArgs): Integer;

implementation

uses
  DRagLint.Core.JsonFile, { JsonDocText }
  DRagLint.Core.Model, DRagLint.CLI.ConsumerDbs, Winapi.Windows, DRagLint.Core.OutputEncoding,
  System.StrUtils,
  System.SysUtils, System.Classes, System.IOUtils, System.JSON, System.DateUtils,
  System.Generics.Collections, System.SyncObjs, Data.DB, FireDAC.Comp.Client, FireDAC.Stan.Async,
  FireDAC.Stan.Param, FireDAC.DApt, TreeSitter, DRagLint.Index.LibraryOracle, DRagLint.Index.CallSites, DRagLint.Core.Interfaces,
  DRagLint.Report.RCallTree, DRagLint.Query.Callers, DRagLint.Report.DotGraph, DRagLint.CLI.GraphRender,
  DRagLint.Charts.Index, DRagLint.Charts.CallCond, DRagLint.CLI.PathConditions,
  DRagLint.Query.CallPath, DRagLint.Query.UsesPath; // dl:unit DRagLint.Query.CallPath accepted -- the call-path default depth belongs to the query unit that walks it

/// <summary>One Mermaid flowchart edge of a call tree (1.69 CHART-CONF, GDK-3): a solid arrow for an EXTRACTED
/// edge, a dotted arrow labelled "inferred N" for an INFERRED one (DotEdgeConfidence).</summary>
/// <param name="AFrom">The sanitised source ID.</param>
/// <param name="ATo">The sanitised target ID.</param>
/// <param name="AConfidence">The index confidence word of the edge (TRCallNode.Confidence).</param>
/// <param name="AOnly">The condition the call runs under; '' = it always runs. Written as a quoted label.</param>
/// <returns>The indented edge line, no line break.</returns>
function MermaidEdge(const AFrom, ATo, AConfidence, AOnly: string): string;
var
  Inferred: Boolean;
  Score: Double;
begin
  Score:= DotEdgeConfidence(AConfidence, Inferred);
  var Condition:= AOnly.Replace('"', '#quot;');
  if Inferred then
  begin
    var Text:= 'inferred ' + FormatFloat('0.00', Score, TFormatSettings.Invariant);
    Result:= if Condition <> '' then Format('  %s -.->|"%s, %s"| %s', [AFrom, Text, Condition, ATo]) else Format('  %s -.->|%s| %s', [AFrom, Text, ATo]);
  end
  else
    Result:= if Condition <> '' then Format('  %s -->|"%s"| %s', [AFrom, Condition, ATo]) else Format('  %s --> %s', [AFrom, ATo]);
end;

/// <summary>Writes into every node of a call tree the condition its call runs under.</summary>
/// <param name="AConditions">Reads the conditions from the sources the index names.</param>
/// <param name="ANode">The node whose children get their condition; its own is left alone.</param>
/// <param name="ACallees">True for a tree of callees.</param>
procedure ReadTreeConditions(AConditions: TCallConditions; var ANode: TRCallNode; ACallees: Boolean);
begin
  for var K: Integer:= 0 to High(ANode.Callers) do
  begin
    var At: string;
    ANode.Callers[K].Only:= if ACallees then AConditions.OnlyOfCalls(ANode.Callers[K].CallRefs, BareName(ANode.Callers[K].QName), At)
      else AConditions.OnlyWhen(ANode.Callers[K].SiteFile, ANode.Callers[K].SiteLine, BareName(ANode.QName));
    ReadTreeConditions(AConditions, ANode.Callers[K], ACallees);
  end;
end;

/// <summary>Writes the conditions of the calls into a call tree.</summary>
/// <param name="ADbPath">The index the tree was read from.</param>
/// <param name="ATree">The tree.</param>
/// <param name="ACallees">True for a tree of callees.</param>
procedure MarkConditions(const ADbPath: string; var ATree: TRCallTree; ACallees: Boolean);
begin
  var Index: TChartsIndex:= TChartsIndex.Create(ADbPath);
  var Conditions: TCallConditions:= TCallConditions.Create(Index);
  try
    ReadTreeConditions(Conditions, ATree.Root, ACallees);
  finally
    Conditions.Free;
    Index.Free;
  end;
end;

/// <summary>One call-tree node as text, its children indented below it.</summary>
/// <param name="ANode">The node.</param>
/// <param name="AIndent">The indent of its line.</param>
/// <param name="ALines">Receives the lines.</param>
procedure RenderNodeText(const ANode: TRCallNode; const AIndent: string; ALines: TStrings);
var
  Line : string;
  Kid  : TRCallNode;
begin
  Line:= AIndent + ANode.QName;
  if ANode.Site <> '' then Line:= Line + Format(' [%s]', [ANode.Site]);
  if ANode.Cycle then Line:= Line + ' (cycle)';
  if ANode.Only <> '' then Line:= Line + ' ' + ConditionMark(ANode.Only);
  ALines.Add(Line);
  if ANode.Cycle then Exit; // already expanded elsewhere -- marker only, no recursion
  for Kid in ANode.Callers do
    RenderNodeText(Kid, AIndent + '  ', ALines);
end;

/// <summary>One call-tree node as JSON (reverse-calltree/1 and both butterfly wings), recursing into its
/// children. 1.69 CHART-CONF (GDK-3): every non-root node carries the provenance of the edge into it --
/// "provenance" EXTRACTED (a resolved fact) or INFERRED (name-only / heuristic), "confidence" (the
/// DotEdgeConfidence score) and "index_confidence" (the word stored in the index).</summary>
/// <param name="ANode">The node.</param>
/// <param name="AIsRoot">True for the tree root: no edge leads into it, so no provenance keys.</param>
/// <returns>A new object; the caller owns it.</returns>
function RCallNodeJson(const ANode: TRCallNode; AIsRoot: Boolean): TJSONObject;
var
  JKids: TJSONArray;
  Kid  : TRCallNode;
  Inferred: Boolean;
  Score: Double;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('qname', ANode.QName);
  Result.AddPair('site' , ANode.Site );
  Result.AddPair('file' , ANode.SiteFile);
  Result.AddPair('line' , TJSONNumber.Create(ANode.SiteLine));
  Result.AddPair('cycle', TJSONBool.Create(ANode.Cycle));
  if not AIsRoot then
  begin
    Score:= DotEdgeConfidence(ANode.Confidence, Inferred);
    Result.AddPair('provenance', DotProvenanceName(Inferred));
    Result.AddPair('confidence', TJSONNumber.Create(Score));
    Result.AddPair('index_confidence', ANode.Confidence);
    AddCondition(Result, ANode.Only);
  end;
  JKids:= TJSONArray.Create;
  for Kid in ANode.Callers do JKids.AddElement(RCallNodeJson(Kid, False));
  Result.AddPair('callers', JKids);
end;

/// <summary>The unit lookup of the shared DOT writer over one store: the file base name of the first symbol
/// with that qualified name; '' when the store does not declare it (a library routine).</summary>
/// <param name="AStore">The open store; the returned function keeps a reference.</param>
/// <returns>A TDotUnitOf for TDotGraph.UnitOf.</returns>
function StoreUnitOf(const AStore: ISymbolStore): TDotUnitOf;
var
  S: ISymbolStore;
begin
  S:= AStore;
  Result:= function(const pId: string): string
    begin
      Result:= '';
      var Syms: TArray<TSymbol>:= S.FindSymbolsByQualifiedName(pId);
      if Length(Syms) > 0 then Result:= ChangeFileExt(ExtractFileName(S.GetFilePath(Syms[0].FileId)), '');
    end;
end;

/// <summary>butterfly's DOT: the callers wing and the callees wing of one root through the shared writer.</summary>
/// <param name="AName">The DOT graph name.</param>
/// <param name="AStore">The store the units are read from.</param>
/// <param name="ACallers">The reverse tree root (its Callers are callers).</param>
/// <param name="ACallees">The forward tree root (its Callers field holds callees).</param>
/// <returns>The DOT text.</returns>
function CallTreesDot(const AName: string; const AStore: ISymbolStore; const ACallers, ACallees: TRCallNode): string;
begin
  var G: TDotGraph:= TDotGraph.Create(AName);
  try
    G.UnitOf:= StoreUnitOf(AStore);
    G.AddCallTree(ACallers, False);
    G.AddCallTree(ACallees, True);
    Result:= G.Render;
  finally
    G.Free;
  end;
end;

/// <summary>reverse-calltree's DOT: every tree (one per overload root) through the shared writer.</summary>
/// <param name="AName">The DOT graph name.</param>
/// <param name="AStore">The store the units are read from.</param>
/// <param name="ATrees">The trees; the first root becomes the graph root.</param>
/// <param name="ACallees">True for forward (callees) trees.</param>
/// <returns>The DOT text.</returns>
function CallTreeListDot(const AName: string; const AStore: ISymbolStore; const ATrees: TList<TRCallTree>;
  ACallees: Boolean): string;
begin
  var G: TDotGraph:= TDotGraph.Create(AName);
  try
    G.UnitOf:= StoreUnitOf(AStore);
    for var T in ATrees do G.AddCallTree(T.Root, ACallees);
    Result:= G.Render;
  finally
    G.Free;
  end;
end;

function DoDumpCallEdges(const AArgs: TArgs): Integer;
var
  Store: ISymbolStore     ;
  Edges: TArray<TCallEdge>;
  E    : TCallEdge        ;
  QName: string           ;
begin
  if not FileExists(AArgs.DbPath) then
  begin
    Writeln(Format('Database not found: %s', [AArgs.DbPath]));
    Exit(2);
  end;
  var RoOk: Boolean;
  Store:= OpenReadOnlyStore(AArgs.DbPath, RoOk);
  if not RoOk then Exit(2); // stale schema: 2 like every bad --db -- 1 is reserved for an EMPTY answer
  Edges:= Store.DumpAllCallEdges;
  for E in Edges do
  begin
    QName:= if E.TargetSymbolId > 0 then Store.GetSymbolById(E.TargetSymbolId).QualifiedName else '';
    Writeln(Format('%d|%s|%s', [E.RefId, QName, E.Confidence]));
  end;
  Result:= 0;
end; // function

type
  /// <summary>Counters of find-callees' external (library-bound) callee pass.</summary>
  TExternalCalleeTally = record
    /// <summary>External callees listed (stored external_target, or bound now by the oracle).</summary>
    Listed: Integer;
    /// <summary>Unresolved calls with a known receiver type that a library COULD bind but
    /// none is open; reported as "M external (library not open)".</summary>
    NotOpen: Integer;
  end;

function FindCalleesLibraryDb(const AArgs: TArgs; var AProjectDb: string): string;
begin
  Result:= '';
  if Length(AArgs.DbPaths) > 1 then
  begin
    var Lib: string;
    SplitConsumerDbs(AArgs, AArgs.DbPaths, AProjectDb, Lib);
    if AProjectDb = '' then AProjectDb:= AArgs.DbPath;
    if Lib = '' then
      for var D: string in AArgs.DbPaths do
        if TFile.Exists(D) and not SameText(ExpandFileName(D), ExpandFileName(AProjectDb)) then
          begin
            Lib:= D;
            Break;
          end;
    Result:= Lib;
  end;
  if (Result = '') and (Length(AArgs.LibraryDbs) > 0) and not SameText(AArgs.LibraryDbs[0], 'none') then
    Result:= AArgs.LibraryDbs[0];
end;

/// <summary>Lists the library-bound callees of one routine: its library calls without parentheses and its unresolved call refs that carry
/// a stored external_target ("edge") or whose receiver_type_text the oracle binds against the
/// open library right now ("oracle").</summary>
/// <param name="AStore">The project store.</param>
/// <param name="AOracle">Oracle over the open library stores (an empty list declines everything).</param>
/// <param name="ALibraryOpen">True when at least one library store is open.</param>
/// <param name="ASymbolId">The enclosing routine.</param>
/// <param name="AForInRows">--all: list the GetEnumerator / MoveNext rows of a for-in over an array, a string or a set too.</param>
/// <param name="AJson">Receives one object per external callee, or nil for text output.</param>
/// <param name="ATally">Incremented.</param>
/// <remarks>Binds only through TLibraryOracle (exactly one type, exactly one member); a decline
/// lists nothing. A site whose type text is known but whose library is not open only counts
/// toward NotOpen, so the answer says what it could not see instead of staying silent.</remarks>
procedure EmitExternalCallees(const AStore: ISymbolStore; AOracle: TLibraryOracle; ALibraryOpen: Boolean;
  ASymbolId: Int64; AForInRows: Boolean; AJson: TJSONArray; var ATally: TExternalCalleeTally);
begin
  for var R: TReference in AStore.GetUnresolvedCallsFromSymbol(ASymbolId) + LibraryCallsWithoutParentheses(AStore, ASymbolId) do  // dl:ok multiple-loop-jumps@bc10 -- REVIEWED 2026-12-25 CTORCALL28: each Continue is one call that cannot be bound; the loop is unchanged, only its source is wider
  begin
    if R.ExternalKind = EXTERNAL_KIND_TYPE then Continue; { a hard cast }
    if not AForInRows and MatchText(R.ExternalTarget, [INTRINSIC_FORIN_GET_ENUMERATOR, INTRINSIC_FORIN_MOVE_NEXT]) then
      Continue; { 2.13: a for-in over an array, a string or a set: nobody wrote a call }
    var QName: string:= R.ExternalTarget;
    var Via  : string:= 'edge';
    if QName = '' then
    begin
      if R.ReceiverTypeText = '' then Continue;
      if not ALibraryOpen then
      begin
        Inc(ATally.NotOpen);
        Continue;
      end;
      var Dot: Integer:= Pos('.', R.ReceiverTypeText);
      var TypeText: string:= (if Dot > 0 then Copy(R.ReceiverTypeText, 1, Dot - 1) else R.ReceiverTypeText);
      var Pending : string:= (if Dot > 0 then Copy(R.ReceiverTypeText, Dot + 1, MaxInt) else '');
      var UsedUnits: TArray<string>:= nil;
      for var U: TUnitUse in AStore.GetUnitUsesForFile(R.FileId) do UsedUnits:= UsedUnits + [LowerCase(U.UnitName)];
      var Reason: string;
      QName:= AOracle.Bind(TypeText, Pending, R.NameText, ekCall, UsedUnits, Reason);
      if QName = '' then Continue;
      Via:= 'oracle';
    end;
    Inc(ATally.Listed);
    if AJson <> nil then
    begin
      var JObj:= TJSONObject.Create;
      JObj.AddPair('target_qname', QName);
      JObj.AddPair('confidence'  , 'library');
      JObj.AddPair('external'    , TJSONTrue.Create);
      JObj.AddPair('via'         , Via);
      JObj.AddPair('receiver_type', R.ReceiverTypeText);
      JObj.AddPair('file', AStore.GetFilePath(R.FileId)); { 2.8 JSON28: where the call is }
      JObj.AddPair('line', TJSONNumber.Create(R.StartLine));
      { D08 / D10 (owner ruling 2026-11-08): only when the stored target is not a routine. }
      if R.ExternalKind = EXTERNAL_KIND_INDIRECT then JObj.AddPair('mode', CALLER_MODE_EVENT)
      else if R.ExternalKind = EXTERNAL_KIND_INTRINSIC then JObj.AddPair('mode', CALLER_MODE_BUILT_IN);
      JObj.AddPair('resolution'   , RESOLUTION_EXTERNAL); { XERJ item 3: LAST key }
      AJson.AddElement(JObj);
    end
    else Writeln(Format('  -> %s   (library, %s)%s', [QName, (if Via = 'edge' then 'by name' else 'resolved now'),
      (if R.ExternalKind = EXTERNAL_KIND_INDIRECT then '  [event]'
       else if R.ExternalKind = EXTERNAL_KIND_INTRINSIC then '  [built-in]' else '')]));
  end; // for R
end;

/// <summary>The routine-kind symbols (procedure / function / method / constructor / destructor)
/// whose bare name is AName -- find-callees --name's target set, the find-callers bare-name rule.</summary>
/// <param name="AStore">The open store to search.</param>
/// <param name="AName">The bare routine name, case-insensitive.</param>
/// <returns>Every matching routine, in store order; empty when none.</returns>
function RoutinesOfBareName(const AStore: ISymbolStore; const AName: string): TArray<TSymbol>;
var
  S: TSymbol       ;
  L: TList<TSymbol>;
begin
  L:= TList<TSymbol>.Create;
  try
    for S in AStore.FindSymbolsByExactName(AName) do
      if CanBeCallTarget(S.Kind) then L.Add(S);
    Result:= L.ToArray;
  finally
    L.Free;
  end; // try
end; // function

function DoFindCallees(const AArgs: TArgs): Integer;
var
  Store  : ISymbolStore     ;
  Targets: TArray<TSymbol>  ;
  T      : TSymbol          ;
  Edges  : TArray<TCallEdge>;
  E      : TCallEdge        ;
  QName  : string           ;
  Total  : Integer          ;
  Ext    : TExternalCalleeTally;
  Oracle : TLibraryOracle   ;
begin
  { 1.52.1 SMALLS: --name <bare> is the find-callers spelling -- every routine of that bare name is a target. }
  var ByName: Boolean:= (AArgs.QName = '') and (AArgs.Name <> '');
  if (AArgs.QName = '') and not ByName then
  begin
    Writeln('Usage: drag-lint find-callees --qname X | --name <bare> [--all] [--json] --db PATH [--db LIBRARY | --library-db LIBRARY]');
    Exit(2);
  end;
  var ProjectDb: string:= AArgs.DbPath;
  var LibraryDb: string:= FindCalleesLibraryDb(AArgs, ProjectDb);
  if not FileExists(ProjectDb) then
  begin
    Writeln(Format('Database not found: %s', [ProjectDb]));
    Exit(2);
  end;
  var RoOk: Boolean;
  Store:= OpenReadOnlyStore(ProjectDb, RoOk);
  if not RoOk then Exit(2); // stale schema: 2 like every bad --db -- 1 is reserved for an EMPTY answer

  Targets:= if ByName then RoutinesOfBareName(Store, AArgs.Name) else Store.FindSymbolsByQualifiedName(AArgs.QName);
  if Length(Targets) = 0 then
  begin
    ReportNotFound(AArgs, Format('symbol not found: %s', [(if ByName then AArgs.Name else AArgs.QName)]));
    Exit(1);
  end;

  { The library is opened read-only and never written; a library that cannot be
    opened degrades to "library not open" with one stderr line, never an error. }
  var LibStores: TArray<ISymbolStore>:= nil;
  if LibraryDb <> '' then
  begin
    var LibOk: Boolean;
    var LibStore: ISymbolStore:= OpenReadOnlyStore(LibraryDb, LibOk, {AQuiet=}True);
    if LibOk then LibStores:= [LibStore]
    else Writeln(ErrOutput, 'NOTE: find-callees: the library index could not be opened (', LibraryDb, '); treated as not open.');
  end;

  Total:= 0;
  Ext:= Default(TExternalCalleeTally);
  Oracle:= TLibraryOracle.Create(LibStores);
  Oracle.SetShadow(Store); { 1.67 COND-READ: a chain into a copied library unit is answered from the project copy }
  var JOut: TJSONArray:= nil;
  if AArgs.AsJson then JOut:= TJSONArray.Create;
  try
    for T in Targets do
    begin
      { several routines share the bare name: say which one the lines below belong to (text mode only;
        --json keeps its flat array, its shape is a contract). }
      if ByName and (Length(Targets) > 1) and not AArgs.AsJson then Writeln('# ', T.QualifiedName);
      Edges:= Store.GetCallEdgesFromSymbol(T.Id);
      { 1.68 READ168 (GitHub #24): an ADDRESS edge (the routine is assigned / passed, not called) is
        listed marked [address] / "edge": "address"; --calls-only leaves it out. }
      Edges:= CallEdgesOnly(Edges, AArgs.CallsOnly);
      var SiteLines: TDictionary<Int64, Integer>:= nil; { 2.8 JSON28: ref id -> line of the call, --json only }
      if AArgs.AsJson and (Length(Edges) > 0) then
      begin
        SiteLines:= TDictionary<Int64, Integer>.Create;
        for var Site: TReference in Store.GetReferencesFromFile(T.FileId) do SiteLines.AddOrSetValue(Site.Id, Site.StartLine);
      end;
      for E in Edges do
      begin
        QName:= if E.TargetSymbolId > 0 then Store.GetSymbolById(E.TargetSymbolId).QualifiedName else '';
        if AArgs.AsJson then
        begin
          var JObj:= TJSONObject.Create;
          JObj.AddPair('target_qname', QName        );
          JObj.AddPair('confidence'  , E.Confidence  );
          if E.EdgeKind <> '' then JObj.AddPair('edge', E.EdgeKind); { 1.68: only on an address edge }
          var SiteLine: Integer;
          if SiteLines.TryGetValue(E.RefId, SiteLine) then
          begin
            JObj.AddPair('file', Store.GetFilePath(T.FileId));
            JObj.AddPair('line', TJSONNumber.Create(SiteLine));
          end;
          JObj.AddPair('resolution'  , ResolutionOfConfidence(E.Confidence)); { XERJ item 3: LAST key }
          JOut.AddElement(JObj);
        end
        else Writeln(Format('  %s  [%s]%s', [QName, E.Confidence, (if E.EdgeKind <> '' then ' [' + E.EdgeKind + ']' else '')]));
        Inc(Total);
      end; // for E
      SiteLines.Free;
      EmitExternalCallees(Store, Oracle, Length(LibStores) > 0, T.Id, AArgs.IndexAll, JOut, Ext);
    end; // for T
    if AArgs.AsJson then Writeln(JsonDocText(JOut))
    else
    begin
      if (Total = 0) and (Ext.Listed = 0) then Writeln('0 callee(s)');
      if (Ext.Listed > 0) or (Ext.NotOpen > 0) then
        Writeln(Format('%d resolved + %d external%s', [Total, Ext.Listed,
          (if Ext.NotOpen > 0 then Format('; %d external (library not open)', [Ext.NotOpen]) else '')]));
    end;
  finally
    JOut.Free;
    Oracle.Free;
  end; // try
  { GitHub #17 (owner ruling 1.52): no callee at all is an EMPTY answer -- exit 1, as
    query find-callers. An external callee whose library is not open still counts. }
  Result:= if (Total = 0) and (Ext.Listed = 0) and (Ext.NotOpen = 0) then 1 else 0;
end; // function

function DoAmbiguousCalls(const AArgs: TArgs): Integer;
var
  Store: ISymbolStore          ;
  Rows : TArray<TResolvedCaller>;
  R    : TResolvedCaller        ;
begin
  if not FileExists(AArgs.DbPath) then
  begin
    Writeln(Format('Database not found: %s', [AArgs.DbPath]));
    Exit(2);
  end;
  var RoOk: Boolean;
  Store:= OpenReadOnlyStore(AArgs.DbPath, RoOk);
  if not RoOk then Exit(2); // stale schema: 2 like every bad --db -- 1 is reserved for an EMPTY answer

  Rows:= Store.GetAmbiguousCalls(AArgs.QName, AArgs.InFile);

  if AArgs.AsJson then
  begin
    var JOut:= TJSONArray.Create;
    try
      for R in Rows do
      begin
        var JObj:= TJSONObject.Create;
        JObj.AddPair('enclosing_qname', R.EnclosingQName);
        JObj.AddPair('file'           , R.Location       );
        JObj.AddPair('confidence'     , R.Confidence     );
        JOut.AddElement(JObj);
      end; // for R
      Writeln(JsonDocText(JOut));
    finally
      JOut.Free;
    end; // try
  end
  else
  begin
    for R in Rows do
      Writeln(Format('  %s  (%s)  [%s]', [R.EnclosingQName, R.Location, R.Confidence]));
    if Length(Rows) = 0 then Writeln('0 ambiguous call(s) -- fully resolved')
    else Writeln(Format('%d ambiguous call(s)', [Length(Rows)]));
  end; // if
  Result:= 0;
end; // function

/// <summary>v14 (D5 T11): resolve a --from/--to/--qname endpoint (a bare name
/// OR a fully-qualified name) to symbol ids, for the call-graph traversal
/// verbs. Tries exact-name first (FindSymbolsByExactName -- lets a test pass a
/// bare method name like 'StepA'), then falls back to qualified-name lookup
/// (FindSymbolsByQualifiedName -- 'unit.TClass.Method'). Returns every matching
/// symbol id (an overloaded/duplicated name yields several); empty array when
/// the name resolves to nothing.</summary>
/// <param name="AStore">The open store to resolve against.</param>
/// <param name="AName">The endpoint name (bare or qualified).</param>
/// <returns>All matching symbol ids (may be empty).</returns>
function ResolveEndpointIds(const AStore: ISymbolStore; const AName: string): TArray<Int64>;
begin
  Result:= ResolveCallPathEndpoint(AStore, AName); { 1.69 GRAPHIFY-5: one resolver, shared with MCP shortest_path }
end; // function

function DoCallPath(const AArgs: TArgs): Integer;  // dl:ok too-many-exit-points@7d64 -- REVIEWED 2026-11-22 SLZ-S02: too-many-exit-points measured 6 Exit statements (max 5), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)
var
  Store   : ISymbolStore ;
  FromIds : TArray<Int64>;
  ToIds   : TArray<Int64>;
  PathIds : TArray<Int64>;
  QNames  : TList<string>;
  ToB     : string       ;
begin
  ToB:= AArgs.RenameTo; // --to reuses RenameTo (rename + call-path never co-run)
  if (AArgs.CallFrom = '') or (ToB = '') then
  begin
    Writeln('Usage: drag-lint call-path --from A --to B [--max-depth N] [--json] --db PATH');
    Exit(2);
  end;
  if not FileExists(AArgs.DbPath) then
  begin
    Writeln(Format('Database not found: %s', [AArgs.DbPath]));
    Exit(2);
  end;
  var RoOk: Boolean;
  Store:= OpenReadOnlyStore(AArgs.DbPath, RoOk);
  if not RoOk then Exit(2); // store-open/corruption failure = 2 (distinct from no-path = 1)

  FromIds:= ResolveEndpointIds(Store, AArgs.CallFrom);
  if Length(FromIds) = 0 then
  begin
    ReportNotFound(AArgs, Format('symbol not found: %s', [AArgs.CallFrom]));
    Exit(2);
  end;
  ToIds:= ResolveEndpointIds(Store, ToB);
  if Length(ToIds) = 0 then
  begin
    ReportNotFound(AArgs, Format('symbol not found: %s', [ToB]));
    Exit(2);
  end;

  { 1.69 GRAPHIFY-5: the walk lives in DRagLint.Query.CallPath, shared with the MCP shortest_path tool.
    1.68: address edges are walked unless --calls-only. }
  var Cap: Integer:= if AArgs.MaxDepth <= 0 then CALL_PATH_DEFAULT_DEPTH else AArgs.MaxDepth;
  PathIds:= FindShortestCallPath(Store, FromIds, ToIds, Cap, AArgs.CallsOnly);

  if Length(PathIds) = 0 then
  begin
    if AArgs.AsJson then
    begin
      var JNo:= TJSONObject.Create;
      try
        JNo.AddPair('found', TJSONBool.Create(False));
        JNo.AddPair('path' , TJSONArray.Create);
        Writeln(JsonDocText(JNo));
      finally JNo.Free; end;
    end
    else Writeln(Format('no path from %s to %s (within max-depth %d)', [AArgs.CallFrom, ToB, Cap]));
    Exit(1); // "not found" is a valid answer, signalled by exit 1
  end;

  QNames:= TList<string>.Create;
  try
    for var Elem in PathIds do
      QNames.Add(Store.GetSymbolById(Elem).QualifiedName);
    var Conditions: TArray<TPathCondition>:= ConditionsOnPath(AArgs.DbPath, Store, PathIds, AArgs.CallsOnly);

    if AArgs.AsJson then
    begin
      var JOut:= TJSONObject.Create;
      try
        JOut.AddPair('found', TJSONBool.Create(True));
        var JArr:= TJSONArray.Create;
        for var Item in QNames do JArr.Add(Item);
        JOut.AddPair('path', JArr);
        JOut.AddPair('conditional', PathConditionsJson(Conditions));
        Writeln(JsonDocText(JOut));
      finally JOut.Free; end;
    end
    else
    begin
      Writeln(string.Join(' -> ', QNames.ToArray));
      for var C: TPathCondition in Conditions do Writeln(C.Line);
    end;
    Result:= 0;
  finally
    QNames.Free;
  end; // try
end; // function

function DoUsesPath(const AArgs: TArgs): Integer;
const
  SECTION_TEXT: array[TUnitUseSection] of string = ('interface', 'implementation', 'program', 'package');
var
  Store : ISymbolStore;
  Hops  : TArray<TUsesHop>;
  FromId: Int64;
  ToId  : Int64;
  RoOk  : Boolean;
begin
  Result:= 2;
  if (AArgs.CallFrom = '') or (AArgs.RenameTo = '') then
    Writeln('Usage: drag-lint call-path --from UnitA --to UnitB --uses [--max-depth N] [--json] --db PATH')
  else if not FileExists(AArgs.DbPath) then
    Writeln(Format('Database not found: %s', [AArgs.DbPath]))
  else
  begin
    Store:= OpenReadOnlyStore(AArgs.DbPath, RoOk);
    if RoOk then
    begin
      FromId:= ResolveUsesUnit(Store, AArgs.CallFrom);
      ToId  := ResolveUsesUnit(Store, AArgs.RenameTo);
      if FromId = 0 then ReportNotFound(AArgs, Format('unit not found in the index: %s', [AArgs.CallFrom]))
      else if ToId = 0 then ReportNotFound(AArgs, Format('unit not found in the index: %s', [AArgs.RenameTo]))
      else
      begin
        var Found: Boolean:= FindShortestUsesPath(Store, FromId, ToId, AArgs.MaxDepth, Hops);
        Result:= if Found then 0 else 1;
        if AArgs.AsJson then
        begin
          var JOut:= TJSONObject.Create;
          try
            JOut.AddPair('found', TJSONBool.Create(Found));
            var JArr:= TJSONArray.Create;
            for var H: TUsesHop in Hops do
            begin
              var JHop:= TJSONObject.Create;
              JHop.AddPair('from', H.FromUnit);
              JHop.AddPair('to', H.ToUnit);
              JHop.AddPair('section', SECTION_TEXT[H.Section]);
              JHop.AddPair('file', H.FilePath);
              JHop.AddPair('line', TJSONNumber.Create(H.Line));
              JArr.AddElement(JHop);
            end;
            JOut.AddPair('hops', JArr);
            Writeln(JsonDocText(JOut));
          finally JOut.Free; end;
        end
        else if not Found then
          Writeln(Format('no path from %s to %s (uses chain, within max-depth %d)', [AArgs.CallFrom, AArgs.RenameTo,
            if AArgs.MaxDepth <= 0 then CALL_PATH_DEFAULT_DEPTH else AArgs.MaxDepth]))
        else if Length(Hops) = 0 then Writeln(Format('%s is %s (0 hops)', [AArgs.CallFrom, AArgs.RenameTo]))
        else
          for var H: TUsesHop in Hops do
            Writeln(Format('%s -> %s  (%s, %s:%d)', [H.FromUnit, H.ToUnit, SECTION_TEXT[H.Section], H.FilePath, H.Line]));
      end;
    end;
  end;
end; // function

type
  /// <summary>What every node of one `callgraph` answer needs.</summary>
  TCallGraphWalk = record
    Store: ISymbolStore;
    Conditions: TCallConditions;
    /// <summary>The nodes printed so far; one that comes again is marked as a cycle and not expanded.</summary>
    Visited: TDictionary<Int64, Boolean>;
    Callees, CallsOnly: Boolean;
  end;

  /// <summary>A routine one step away, and the condition it is called under; '' when one of its calls always runs.</summary>
  TCallGraphStep = record
    Id: Int64;
    Only: string;
  end;

/// <summary>The routines a routine calls, each once, in the order of their first call.</summary>
/// <param name="AWalk">The walk.</param>
/// <param name="AId">The caller.</param>
/// <returns>The callees that are in the index.</returns>
function CalleeSteps(const AWalk: TCallGraphWalk; AId: Int64): TArray<TCallGraphStep>;
begin
  Result:= [];
  var Refs: TDictionary<Int64, TArray<Int64>>:= TDictionary<Int64, TArray<Int64>>.Create;
  try
    for var E: TCallEdge in CallEdgesOnly(AWalk.Store.GetCallEdgesFromSymbol(AId), AWalk.CallsOnly) do
    begin
      if E.TargetSymbolId <= 0 then Continue;
      var Known: TArray<Int64>;
      if not Refs.TryGetValue(E.TargetSymbolId, Known) then
      begin
        var Step: TCallGraphStep:= Default(TCallGraphStep);
        Step.Id:= E.TargetSymbolId;
        Result:= Result + [Step];
      end;
      Refs.AddOrSetValue(E.TargetSymbolId, Known + [E.RefId]);
    end;
    for var K: Integer:= 0 to High(Result) do
    begin
      var At: string;
      Result[K].Only:= AWalk.Conditions.OnlyOfCalls(Refs[Result[K].Id], BareName(AWalk.Store.GetSymbolById(Result[K].Id).QualifiedName), At);
    end;
  finally
    Refs.Free;
  end;
end;

/// <summary>The routines that call a routine, each once, in the order of their first call.</summary>
/// <param name="AWalk">The walk.</param>
/// <param name="AId">The called routine.</param>
/// <param name="AName">Its bare name.</param>
/// <returns>The callers.</returns>
function CallerSteps(const AWalk: TCallGraphWalk; AId: Int64; const AName: string): TArray<TCallGraphStep>;
begin
  Result:= [];
  var Places: TDictionary<Int64, Integer>:= TDictionary<Int64, Integer>.Create;
  try
    for var C: TResolvedCaller in ResolvedCallsOnly(AWalk.Store.FindResolvedCallers(AId), AWalk.CallsOnly) do
    begin
      if C.EnclosingSymbolId <= 0 then Continue;
      var K: Integer;
      if not Places.TryGetValue(C.EnclosingSymbolId, K) then
      begin
        var Step: TCallGraphStep;
        Step.Id:= C.EnclosingSymbolId;
        Step.Only:= AWalk.Conditions.OnlyWhen(C.FullPath, C.CallSiteLine, AName);
        Places.Add(Step.Id, Length(Result));
        Result:= Result + [Step];
      end
      else if (Result[K].Only <> '') and (AWalk.Conditions.OnlyWhen(C.FullPath, C.CallSiteLine, AName) = '') then
        Result[K].Only:= '';
    end;
  finally
    Places.Free;
  end;
end;

/// <summary>The next nodes of a node of `callgraph`.</summary>
/// <param name="AWalk">The walk; its direction decides.</param>
/// <param name="AId">The node.</param>
/// <param name="AQName">Its qualified name.</param>
/// <returns>Callees or callers.</returns>
function NextSteps(const AWalk: TCallGraphWalk; AId: Int64; const AQName: string): TArray<TCallGraphStep>;
begin
  Result:= if AWalk.Callees then CalleeSteps(AWalk, AId) else CallerSteps(AWalk, AId, BareName(AQName));
end;

/// <summary>v14 (D5 T11): prints one node of `callgraph` and, down to ADepth, what follows it. A node that was printed before gets `(cycle)` and is not
/// expanded, so the walk ends.</summary>
/// <param name="AWalk">The walk.</param>
/// <param name="AStep">The node and the condition of the call that leads to it.</param>
/// <param name="ADepth">Remaining depth; 0 = no children.</param>
/// <param name="AIndent">The indent of its line.</param>
procedure RenderCallGraphText(const AWalk: TCallGraphWalk; const AStep: TCallGraphStep; ADepth: Integer; const AIndent: string);
begin
  var QName: string:= AWalk.Store.GetSymbolById(AStep.Id).QualifiedName;
  var Cycle: Boolean:= AWalk.Visited.ContainsKey(AStep.Id);
  Writeln(AIndent + QName + (if Cycle then ' (cycle)' else '') + (if AStep.Only <> '' then ' ' + ConditionMark(AStep.Only) else ''));
  if Cycle then Exit;
  AWalk.Visited.Add(AStep.Id, True);
  if ADepth <= 0 then Exit;
  for var Step: TCallGraphStep in NextSteps(AWalk, AStep.Id, QName) do
    RenderCallGraphText(AWalk, Step, ADepth - 1, AIndent + '  ');
end;

/// <summary>v14 (D5 T11): one node of `callgraph` as JSON: qname, only_when when its call runs under a condition, children; a node that was given before has
/// cycle instead of children.</summary>
/// <param name="AWalk">The walk.</param>
/// <param name="AStep">The node and the condition of the call that leads to it.</param>
/// <param name="ADepth">Remaining depth; 0 = no children.</param>
/// <returns>A new object; the caller owns it.</returns>
function BuildCallGraphJson(const AWalk: TCallGraphWalk; const AStep: TCallGraphStep; ADepth: Integer): TJSONObject;
begin
  var QName: string:= AWalk.Store.GetSymbolById(AStep.Id).QualifiedName;
  Result:= TJSONObject.Create;
  Result.AddPair('qname', QName);
  AddCondition(Result, AStep.Only);
  if AWalk.Visited.ContainsKey(AStep.Id) then
  begin
    Result.AddPair('cycle', TJSONBool.Create(True));
    Exit;
  end;
  AWalk.Visited.Add(AStep.Id, True);
  var Kids: TJSONArray:= TJSONArray.Create;
  Result.AddPair('children', Kids);
  if ADepth <= 0 then Exit;
  for var Step: TCallGraphStep in NextSteps(AWalk, AStep.Id, QName) do
    Kids.AddElement(BuildCallGraphJson(AWalk, Step, ADepth - 1));
end;
function DoCallGraph(const AArgs: TArgs): Integer;  // dl:ok too-many-exit-points@311b -- REVIEWED 2026-11-22 SLZ-S02: too-many-exit-points measured 6 Exit statements (max 5), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)
var
  Store  : ISymbolStore              ;
  RootIds: TArray<Int64>             ;
  Dir    : string                    ;
  Depth  : Integer                   ;
  Rid    : Int64                     ;
begin
  if AArgs.QName = '' then
  begin
    Writeln('Usage: drag-lint callgraph --qname X [--direction callers|callees] [--depth N] [--json|--format text|json] --db PATH');
    Exit(2);
  end;
  if not FileExists(AArgs.DbPath) then
  begin
    Writeln(Format('Database not found: %s', [AArgs.DbPath]));
    Exit(2);
  end;

  Dir:= LowerCase(Trim(AArgs.Direction));
  if Dir = '' then Dir:= 'callees';
  if (Dir <> 'callees') and (Dir <> 'callers') then
  begin
    Writeln(Format('ERROR: --direction must be callers|callees (got "%s")', [AArgs.Direction]));
    Exit(2);
  end;
  Depth:= AArgs.Depth;
  if Depth < 0 then Depth:= 0;

  { --format WAS PARSED AND NEVER READ (Gitea drag-lint#16): `--format dot`
    printed the text tree with exit 0, so a caller asking for a graph got
    something else and no sign of it. json is the --json the other verbs also
    accept as --format json; text is the default; anything else is refused
    and pointed at the verb that does draw graphs. }
  var Fmt: string:= LowerCase(Trim(AArgs.Format));
  if (Fmt <> '') and (Fmt <> 'text') and (Fmt <> 'json') then
  begin
    Writeln(ErrOutput, Format('ERROR: callgraph --format must be text|json (got "%s"); ' +
      'for dot or mermaid use: drag-lint reverse-calltree --qname X --direction %s --format %s', [AArgs.Format, Dir, Fmt]));
    Exit(2);
  end;

  var RoOk: Boolean;
  Store:= OpenReadOnlyStore(AArgs.DbPath, RoOk);
  if not RoOk then Exit(2); // store-open/corruption failure = 2 (distinct from unresolved-qname = 1)

  RootIds:= ResolveEndpointIds(Store, AArgs.QName);
  if Length(RootIds) = 0 then
  begin
    ReportNotFound(AArgs, Format('symbol not found: %s', [AArgs.QName]));
    Exit(1);
  end;

  var CondIndex: TChartsIndex:= TChartsIndex.Create(AArgs.DbPath);
  var Walk: TCallGraphWalk;
  Walk.Store:= Store;
  Walk.Callees:= Dir = 'callees';
  Walk.CallsOnly:= AArgs.CallsOnly;
  Walk.Conditions:= TCallConditions.Create(CondIndex);
  Walk.Visited:= TDictionary<Int64, Boolean>.Create;
  var JRoots: TJSONArray:= TJSONArray.Create;
  try
    for Rid in RootIds do
    begin
      Walk.Visited.Clear;
      var Root: TCallGraphStep:= Default(TCallGraphStep);
      Root.Id:= Rid;
      if not (AArgs.AsJson or (Fmt = 'json')) then
      begin
        RenderCallGraphText(Walk, Root, Depth, '');
        Continue;
      end;
      var JTree: TJSONObject:= BuildCallGraphJson(Walk, Root, Depth);
      AddStalenessPairs(JTree, AArgs.DbPath); { ENG-3 }
      JRoots.AddElement(JTree);
    end;
    // A single root prints the bare object; multiple (overloads) print an array.
    if JRoots.Count = 1 then Writeln(JsonDocText(JRoots[0] as TJSONObject))
    else if JRoots.Count > 1 then Writeln(JsonDocText(JRoots));
  finally
    JRoots.Free;
    Walk.Visited.Free;
    Walk.Conditions.Free;
    CondIndex.Free;
  end;
  Result:= 0;
end; // function

function DoReverseCallTree(const AArgs: TArgs): Integer;  // dl:ok too-many-exit-points@eb0a -- REVIEWED 2026-11-22 SLZ-S02: too-many-exit-points measured 7 Exit statements (max 5), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)
var
  Dbs    : TArray<string>;
  Db     : string        ;
  StoreDb: string        ;
  Store  : ISymbolStore  ;
  RootIds: TArray<Int64> ;
  Depth  : Integer       ;
  Fmt    : string        ;
  AnyRead: Boolean       ;
  Dir    : string        ;
  Rid    : Int64         ;
  Trees  : TList<TRCallTree>;
  Opts   : TRCallOptions ;
  RenderCode: Integer    ; // --render: RenderGraphBundle's exit code

  function SanitizeId(const AName: string): string;
  var
    Ch: Char;
  begin
    Result:= '';
    for Ch in AName do
      Result:= if CharInSet(Ch, ['A'..'Z', 'a'..'z', '0'..'9', '_']) then Result + Ch else Result + '_';
    if (Result = '') or CharInSet(Result[1], ['0'..'9']) then Result:= '_' + Result;
  end;



  function BuildSummaryJson(const ASummary: TRCallSummary): TJSONObject;
  begin
    Result:= TJSONObject.Create;
    Result.AddPair('node_count'      , TJSONNumber.Create(ASummary.NodeCount      ));
    Result.AddPair('max_depth_reached', TJSONNumber.Create(ASummary.MaxDepthReached));
    Result.AddPair('cycle_count'     , TJSONNumber.Create(ASummary.CycleCount     ));
    Result.AddPair('truncated'       , TJSONBool.Create(ASummary.Truncated        ));
  end; // function

  function BuildTreeJson(const ATree: TRCallTree): TJSONObject;
  begin
    Result:= TJSONObject.Create;
    Result.AddPair('schema' , 'reverse-calltree/1'    );
    Result.AddPair('root'   , RCallNodeJson(ATree.Root, True));
    Result.AddPair('summary', BuildSummaryJson(ATree.Summary));
  end; // function

  { An edge always points from the CALLER to the CALLEE. The children of a
    callers tree are callers (Kid -> ANode); the children of a callees tree --
    stored in the same Callers field -- are callees, so the arrow turns round
    (ANode -> Kid). Without that the callees graph claimed every callee called
    the root (Gitea drag-lint#14); butterfly's callees wing already did this. }
  procedure RenderNodeChart(const ANode: TRCallNode; ABuf: TStringBuilder; AIsDot: Boolean; ACalleeTree: Boolean);
  var
    Kid : TRCallNode;
    From: string    ;
    Dest: string    ;
  begin
    for Kid in ANode.Callers do
    begin
      if ACalleeTree then
      begin
        From:= ANode.QName;
        Dest:= Kid.QName;
      end
      else
      begin
        From:= Kid.QName;
        Dest:= ANode.QName;
      end;
      if AIsDot then ABuf.AppendLine(Format('  "%s" -> "%s";', [From, Dest]))
      else ABuf.AppendLine(MermaidEdge(SanitizeId(From), SanitizeId(Dest), Kid.Confidence, Kid.Only));
      if not Kid.Cycle then RenderNodeChart(Kid, ABuf, AIsDot, ACalleeTree);
    end;
  end; // procedure

  { --output F writes the rendering to F (and says so on stdout), like butterfly and
    callgraph; without it the rendering goes to stdout. Until 1.41 the flag was parsed and
    ignored here. }
  procedure EmitRendering(const AText: string);
  begin
    if AArgs.Output <> '' then
    begin
      WriteOutputFile(AArgs.Output, AText);
      Writeln('Wrote ', AArgs.Output);
    end
    else Writeln(AText);
  end; // procedure

begin
  if not ExplicitDbsExist(AArgs, 'reverse-calltree') then Exit(2);
  if AArgs.QName = '' then
  begin
    ReportNotFoundFor(AArgs.AsJson or SameText(AArgs.Format, 'json'), 'Usage: drag-lint reverse-calltree --qname X [--direction callers|callees] [--depth N] [--format text|json|dot|mermaid] [--json] [--render <folder>] --db PATH');
    Exit(2);
  end;

  Fmt:= LowerCase(Trim(AArgs.Format));
  if AArgs.RenderDir <> '' then Fmt:= 'dot'; { 1.69 SHOW-GRAPH: --render draws the dot }
  RenderCode:= 0;

  Depth:= AArgs.Depth;
  if Depth < 0 then Depth:= 0;

  { --direction is SHARED with callgraph (TArgs.Direction), whose parser
    default is empty (per-verb default applied here, not globally -- see
    ParseArgs). reverse-calltree's historic behaviour is the UPWARD callers
    tree, so empty/absent/invalid --direction must resolve to 'callers', NOT
    callgraph's 'callees' default; only an explicit 'callees' switches this
    verb to the DOWNWARD tree via BuildForwardCallTree. }
  Dir:= LowerCase(Trim(AArgs.Direction));
  if (Dir <> 'callers') and (Dir <> 'callees') then Dir:= 'callers';

  Dbs:= ResolveConsumerDbs(AArgs);
  if Length(Dbs) = 0 then
  begin
    ReportNotFoundFor(AArgs.AsJson or (Fmt = 'json'), 'ERROR: no drag-lint index found. Pass --db <file.sqlite> or build the index first.');
    Exit(2);
  end;

  // Multi-db root resolution: use the FIRST db whose ResolveEndpointIds(qname)
  // is non-empty (mirrors DoHover's multi-db precedent). Exit 1 only if NO db
  // resolves the qname; exit 2 if no --db is even readable.
  Store  := nil;
  RootIds:= nil;
  AnyRead:= False;
  for Db in Dbs do
  begin
    if not TFile.Exists(Db) then Continue;
    var RoOk: Boolean;
    var CandidateStore: ISymbolStore:= OpenReadOnlyStore(Db, RoOk);
    if not RoOk then
    begin
      if StaleDbRefusesRun(AArgs, 'reverse-calltree', Db) then Exit(2);
      Continue; { manifest-resolved: stale DB reported, scan the rest }
    end;
    AnyRead:= True;
    var CandidateIds: TArray<Int64>:= ResolveEndpointIds(CandidateStore, AArgs.QName);
    if Length(CandidateIds) > 0 then
    begin
      Store  := CandidateStore;
      StoreDb:= Db; { ENG-3: the envelope's stale/stale_files describe THIS index }
      RootIds:= CandidateIds;
      Break;
    end;
  end;
  { An index was read but none resolved the qname: that is "not found" (exit 1), as the comment
    above promises -- not "no readable index" (exit 2), which this used to print for both. }
  if (Store = nil) and AnyRead then
  begin
    ReportNotFoundFor(AArgs.AsJson or (Fmt = 'json'), Format('symbol not found: %s', [AArgs.QName]));
    Exit(1);
  end;
  if Store = nil then
  begin
    ReportNotFoundFor(AArgs.AsJson or (Fmt = 'json'), 'ERROR: no readable drag-lint index among --db path(s)');
    Exit(2);
  end;
  if Length(RootIds) = 0 then
  begin
    ReportNotFoundFor(AArgs.AsJson or (Fmt = 'json'), Format('symbol not found: %s', [AArgs.QName]));
    Exit(1);
  end;

  Opts.Depth:= Depth;
  Opts.CallsOnly:= AArgs.CallsOnly; { 1.68 READ168: --calls-only skips address edges }

  Trees:= TList<TRCallTree>.Create;
  try
    for Rid in RootIds do
      if Dir = 'callees' then
        Trees.Add(BuildForwardCallTree(Store, Rid, Opts))
      else
        Trees.Add(BuildReverseCallTree(Store, Rid, Opts));

    for var K: Integer:= 0 to Trees.Count - 1 do
    begin
      var Tree: TRCallTree:= Trees[K];
      MarkConditions(StoreDb, Tree, Dir = 'callees');
      Trees[K]:= Tree;
    end;

    if Fmt = 'dot' then
    begin
      { 1.69 SHOW-GRAPH: the shared writer merges call sites (xN), labels Class.Method + unit, colours by unit }
      var DotText:= CallTreeListDot('DragLintReverseCallTree', Store, Trees, Dir = 'callees');
      if AArgs.RenderDir <> '' then RenderCode:= RenderGraphBundle(DotText, AArgs.RenderDir, 'Reverse Call Tree ' + AArgs.QName)
      else EmitRendering(DotText);
    end
    else if Fmt = 'mermaid' then
    begin
      var Buf: TStringBuilder:= TStringBuilder.Create;
      try
        Buf.AppendLine('%% Generated by drag-lint reverse-calltree');
        Buf.AppendLine('graph LR');
        for var T in Trees do RenderNodeChart(T.Root, Buf, False, Dir = 'callees');
        EmitRendering(Buf.ToString);
      finally
        Buf.Free;
      end;
    end
    else if (Fmt = 'json') or ((Fmt = '') and AArgs.AsJson) then
    begin
      var JRoots: TJSONArray:= TJSONArray.Create;
      try
        for var T in Trees do
        begin
          var JTree: TJSONObject:= BuildTreeJson(T);
          AddStalenessPairs(JTree, StoreDb); { ENG-3 }
          JRoots.AddElement(JTree);
        end;
        // A single root prints the bare object; multiple (overloads) print an array.
        if JRoots.Count = 1 then EmitRendering(JsonDocText(JRoots[0] as TJSONObject))
        else EmitRendering(JsonDocText(JRoots));
      finally
        JRoots.Free;
      end;
    end
    else // text (default, or explicit --format text)
    begin
      var Lines: TStringList:= TStringList.Create;
      try
        for var T in Trees do RenderNodeText(T.Root, '', Lines);
        EmitRendering(Lines.Text);
      finally
        Lines.Free;
      end;
    end;
  finally
    Trees.Free;
  end; // try
  Result:= RenderCode;
end; // function

{ AIds without the symbols that are no routine, when one is a routine. ACandidates names them (at most six) when they
  have different qualified names, else ''. }
function RoutinesFirst(const AStore: ISymbolStore; const AIds: TArray<Int64>; out ACandidates: string): TArray<Int64>;
const
  SHOWN = 6;
begin
  Result:= [];
  for var Id in AIds do
    if AStore.GetSymbolById(Id).Kind in [skProcedure, skFunction, skMethod, skConstructor, skDestructor] then
      Result:= Result + [Id];
  if Result = nil then
    Result:= AIds;
  var Names: TArray<string>:= [];
  for var Id in Result do
  begin
    var QName:= AStore.GetSymbolById(Id).QualifiedName;
    if IndexText(QName, Names) < 0 then
      Names:= Names + [QName];
  end;
  ACandidates:= '';
  if Length(Names) > 1 then
    ACandidates:= string.Join(', ', Copy(Names, 0, SHOWN)) + (if Length(Names) > SHOWN then Format(' and %d more', [Length(Names) - SHOWN]) else '');
end;

function DoButterfly(const AArgs: TArgs): Integer;  // dl:ok too-many-exit-points@d9ba -- REVIEWED 2026-12-26 SELFLZ29: grown to too-many-exit-points 7, the reason stands; REVIEWED 2026-11-22 SLZ-S02: too-many-exit-points measured 6 Exit statements (max 5), pre-existing shape; splitting it is a refactor of its own, out of scope for a lint pass (Q10 a)
var
  Dbs      : TArray<string>;
  Db       : string        ;
  StoreDb  : string        ;
  Store    : ISymbolStore  ;
  RootIds  : TArray<Int64> ;
  Depth    : Integer       ;
  Fmt      : string        ;
  Opts     : TRCallOptions ;
  ReverseTree: TRCallTree  ;
  ForwardTree: TRCallTree  ;
  RenderCode : Integer     ; // --render: RenderGraphBundle's exit code

  function SanitizeId(const AName: string): string;
  var
    Ch: Char;
  begin
    Result:= '';
    for Ch in AName do
      Result:= if CharInSet(Ch, ['A'..'Z', 'a'..'z', '0'..'9', '_']) then Result + Ch else Result + '_';
    if (Result = '') or CharInSet(Result[1], ['0'..'9']) then Result:= '_' + Result;
  end;



  function BuildSummaryJson(const ASummary: TRCallSummary): TJSONObject;
  begin
    Result:= TJSONObject.Create;
    Result.AddPair('node_count'      , TJSONNumber.Create(ASummary.NodeCount      ));
    Result.AddPair('max_depth_reached', TJSONNumber.Create(ASummary.MaxDepthReached));
    Result.AddPair('cycle_count'     , TJSONNumber.Create(ASummary.CycleCount     ));
    Result.AddPair('truncated'       , TJSONBool.Create(ASummary.Truncated        ));
  end; // function

  function BuildTreeJson(const ATree: TRCallTree): TJSONObject;
  begin
    Result:= TJSONObject.Create;
    Result.AddPair('schema' , 'reverse-calltree/1'    );
    Result.AddPair('root'   , RCallNodeJson(ATree.Root, True));
    Result.AddPair('summary', BuildSummaryJson(ATree.Summary));
  end; // function

  // AReverseEdges=False: caller orientation (Kid -> ANode), the existing
  // reverse-tree emit direction, used for the CALLERS wing. AReverseEdges=True:
  // emits the OPPOSITE (ANode -> Kid), used for the CALLEES wing (ANode.Callers
  // holds the callees for a forward tree; field name kept for record reuse --
  // see TRCallNode doc comment).
  procedure RenderNodeChart(const ANode: TRCallNode; ABuf: TStringBuilder; AIsDot: Boolean; AReverseEdges: Boolean);
  var
    Kid: TRCallNode;
  begin
    for Kid in ANode.Callers do
    begin
      if AIsDot then
      begin
        if AReverseEdges then ABuf.AppendLine(Format('  "%s" -> "%s";', [ANode.QName, Kid.QName]))
        else ABuf.AppendLine(Format('  "%s" -> "%s";', [Kid.QName, ANode.QName]));
      end
      else
      begin
        if AReverseEdges then ABuf.AppendLine(MermaidEdge(SanitizeId(ANode.QName), SanitizeId(Kid.QName), Kid.Confidence, Kid.Only))
        else ABuf.AppendLine(MermaidEdge(SanitizeId(Kid.QName), SanitizeId(ANode.QName), Kid.Confidence, Kid.Only));
      end;
      if not Kid.Cycle then RenderNodeChart(Kid, ABuf, AIsDot, AReverseEdges);
    end;
  end; // procedure

begin
  if not ExplicitDbsExist(AArgs, 'butterfly') then Exit(2);
  if AArgs.QName = '' then
  begin
    Writeln('Usage: drag-lint butterfly --qname X [--depth N] [--format dot|mermaid|text|json] [--output F] [--render <folder>] --db PATH');
    Exit(2);
  end;

  Fmt:= LowerCase(Trim(AArgs.Format));
  if (Fmt = '') and AArgs.AsJson then Fmt:= 'json'; { 2.7 LOCK27: --json printed DOT }
  if (Fmt = '') or (AArgs.RenderDir <> '') then Fmt:= 'dot'; // chart verb -- default dot (unlike reverse-calltree's text default); --render draws the dot

  Depth:= AArgs.Depth;
  if Depth < 0 then Depth:= 0;

  Dbs:= ResolveConsumerDbs(AArgs);
  if Length(Dbs) = 0 then
  begin
    Writeln('ERROR: no drag-lint index found. Pass --db <file.sqlite> or build the index first.');
    Exit(2);
  end;

  // Multi-db root resolution: first db whose ResolveEndpointIds(qname) is
  // non-empty wins. AnyDbOpened tracks whether at least one --db path opened
  // read-only successfully, INDEPENDENT of whether the qname resolved in it --
  // this distinguishes "no readable db at all" (exit 2) from "every db opened
  // fine but none of them declares this qname" (exit 1). NOTE: DoReverseCallTree's
  // equivalent loop lacks this distinction (Store only gets assigned on a qname
  // match, so an all-readable-but-unresolved-qname run there falls through to
  // the SAME "no readable index" exit-2 message instead of exit 1 -- a
  // pre-existing bug, not fixed here since it is out of scope for this verb).
  Store  := nil;
  RootIds:= nil;
  var AnyDbOpened: Boolean:= False;
  for Db in Dbs do
  begin
    if not TFile.Exists(Db) then Continue;
    var RoOk: Boolean;
    var CandidateStore: ISymbolStore:= OpenReadOnlyStore(Db, RoOk);
    if not RoOk then
    begin
      if StaleDbRefusesRun(AArgs, 'butterfly', Db) then Exit(2);
      Continue; { manifest-resolved: stale DB reported, scan the rest }
    end;
    AnyDbOpened:= True;
    var CandidateIds: TArray<Int64>:= ResolveEndpointIds(CandidateStore, AArgs.QName);
    if Length(CandidateIds) > 0 then
    begin
      Store  := CandidateStore;
      StoreDb:= Db; { ENG-3: the envelope's stale/stale_files describe THIS index }
      RootIds:= CandidateIds;
      Break;
    end;
  end;
  if not AnyDbOpened then
  begin
    Writeln('ERROR: no readable drag-lint index among --db path(s)');
    Exit(2);
  end;
  if Store = nil then
  begin
    ReportNotFoundFor(AArgs.AsJson or SameText(AArgs.Format, 'json'), Format('symbol not found: %s', [AArgs.QName]));
    Exit(1);
  end;

  Opts.Depth:= Depth;
  Opts.CallsOnly:= AArgs.CallsOnly; { 1.68 READ168: --calls-only skips address edges }

  // One center node: overloads share a qualified name, the first one is drawn. Different
  // qualified names under one bare name are refused with the candidates, as the ask verb does.
  var Shared: string;
  RootIds:= RoutinesFirst(Store, RootIds, Shared);
  if Shared <> '' then
  begin
    ReportNotFoundFor(AArgs.AsJson or SameText(AArgs.Format, 'json'), Format('%s is ambiguous: %s. Pass a qualified name.', [AArgs.QName, Shared]));
    Exit(1);
  end;
  RenderCode:= 0;
  ReverseTree:= BuildReverseCallTree(Store, RootIds[0], Opts);
  ForwardTree:= BuildForwardCallTree(Store, RootIds[0], Opts);
  MarkConditions(StoreDb, ReverseTree, False);
  MarkConditions(StoreDb, ForwardTree, True);

  if (Fmt = 'dot') or (Fmt = 'mermaid') then
  begin
    var Buf: TStringBuilder:= TStringBuilder.Create;
    try
      if Fmt = 'dot' then
        Buf.Append(CallTreesDot('DragLintButterfly', Store, ReverseTree.Root, ForwardTree.Root)) { 1.69 SHOW-GRAPH: shared writer }
      else
      begin
        Buf.AppendLine('%% Generated by drag-lint butterfly');
        Buf.AppendLine('graph LR');
        RenderNodeChart(ReverseTree.Root, Buf, False, False); // callers wing: caller -> X
        RenderNodeChart(ForwardTree.Root, Buf, False, True);  // callees wing: X -> callee
      end;

      if AArgs.RenderDir <> '' then RenderCode:= RenderGraphBundle(Buf.ToString, AArgs.RenderDir, 'Call Graph (Butterfly) ' + AArgs.QName)
      else if AArgs.Output <> '' then
      begin
        WriteOutputFile(AArgs.Output, Buf.ToString);
        Writeln('Wrote ', AArgs.Output);
      end
      else Writeln(Buf.ToString);
    finally
      Buf.Free;
    end;
  end
  else if (Fmt = 'json') or AArgs.AsJson then
  begin
    var JOut: TJSONObject:= TJSONObject.Create;
    try
      JOut.AddPair('schema' , 'butterfly/1'    );
      JOut.AddPair('qname'  , ReverseTree.Root.QName);
      JOut.AddPair('callers', BuildTreeJson(ReverseTree));
      JOut.AddPair('callees', BuildTreeJson(ForwardTree));
      AddStalenessPairs(JOut, StoreDb); { ENG-3 }
      var OutStr: string:= JsonDocText(JOut);
      if AArgs.Output <> '' then
      begin
        WriteOutputFile(AArgs.Output, OutStr);
        Writeln('Wrote ', AArgs.Output);
      end
      else Writeln(OutStr);
    finally
      JOut.Free;
    end;
  end
  else // text (default explicit --format text)
  begin
    var Lines: TStringList:= TStringList.Create;
    try
      Lines.Add('CALLERS (upward):');
      RenderNodeText(ReverseTree.Root, '  ', Lines);
      Lines.Add('CALLEES (downward):');
      RenderNodeText(ForwardTree.Root, '  ', Lines);
      if AArgs.Output <> '' then
      begin
        WriteOutputFile(AArgs.Output, Lines.Text);
        Writeln('Wrote ', AArgs.Output);
      end
      else Writeln(Lines.Text);
    finally
      Lines.Free;
    end;
  end;
  Result:= RenderCode;
end; // function

end.
