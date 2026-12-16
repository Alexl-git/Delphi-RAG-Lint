unit DLT.Area.V169ShowGraph;

/// <summary>Area manifest "v169showgraph": 1.69 SHOW-GRAPH -- the shared report DOT writer and the graph-shaped
/// verbs that draw through it (butterfly, reverse-calltree, implementors, graph, cycles --format dot); 1.69.1: the edges
/// the cycles picture marks per recipe, and the --library-db argument check.</summary>
/// <remarks>New tests, not twins of a PowerShell runner.</remarks>

interface

implementation

uses
  DLT.V169ShowGraph.CyclesR3,
  DLT.V169ShowGraph.LibraryDbArg,
  DLT.V169ShowGraph.DotWriter,
  DLT.V169ShowGraph.Verbs;

end.
