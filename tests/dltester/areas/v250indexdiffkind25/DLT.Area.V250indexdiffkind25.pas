unit DLT.Area.V250indexdiffkind25;

/// <summary>Area manifest "v250indexdiffkind25": DLTester tests of the 2.5 lane INDEXDIFFKIND25 -- tools\measure\index_db_diff.ps1
/// compares EVERY column of each compared table (call_edges.edge_kind was dropped from the select, so 458 edges that changed
/// call -> address were reported "IDENTICAL").</summary>
/// <remarks>No PowerShell runner: Delphi-only.</remarks>

interface

implementation

uses
  DLT.V250indexdiffkind25.EdgeKind;

end.
