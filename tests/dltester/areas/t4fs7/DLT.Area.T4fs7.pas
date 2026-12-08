unit DLT.Area.T4fs7;  // dl:ok unit-used-by-no-unit@c202 -- REVIEWED 2026-12-08 DTEST4F: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4fs7": DLTester twins of runners of DTEST4F slice 7 (1.68/1.69; serve / MCP, python, node and real-DB runners redesigned onto scratch fixture DBs). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call is spawned; stdio sessions use DLT.T4f.Common; no twin touches a real DB, runs dcc, msbuild, python, node or VS Code.</remarks>

interface

implementation

uses
  DLT.T4fs7.FormsCsvV10,
  DLT.T4fs7.FormsCsvV6,
  DLT.T4fs7.FormsCsvV8,
  DLT.T4fs7.FormsCsvV9,
  DLT.T4fs7.McpRenameRefusals,
  DLT.T4fs7.NeighborsGraphExport,
  DLT.T4fs7.QueryCaseInsensitive,
  DLT.T4fs7.RenameWriteExplicitLibraryMcp,
  DLT.T4fs7.ServeMultidbWarningGuard,
  DLT.T4fs7.ServeWireUtf8,
  DLT.T4fs7.V151ServeAllDbs,
  DLT.T4fs7.V1523Gh20,
  DLT.T4fs7.V1523Gh21,
  DLT.T4fs7.V165OrmqMcp,
  DLT.T4fs7.V166TailsF;

end.
