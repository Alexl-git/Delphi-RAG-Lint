unit DLT.Area.V169ShowGraph;  // dl:ok unit-used-by-no-unit@0000 -- REVIEWED 2026-12-11 SHOW-GRAPH: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v169showgraph": 1.69 SHOW-GRAPH -- the shared report DOT writer and the graph-shaped
/// verbs that draw through it (butterfly, reverse-calltree, implementors, graph, cycles --format dot).</summary>
/// <remarks>New tests, not twins of a PowerShell runner.</remarks>

interface

implementation

uses
  DLT.V169ShowGraph.DotWriter,
  DLT.V169ShowGraph.Verbs;

end.
