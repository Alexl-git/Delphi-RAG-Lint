unit DLT.Area.T4fs14;  // dl:ok unit-used-by-no-unit@c202 -- REVIEWED 2026-12-09 DTEST4F: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4fs14": DLTester twins of runners of DTEST4F slice 14, helper h3 (1.68/1.69; the index / info / refs runners that read the scratch DB with python or DlSqlite, redesigned onto `sql --json` and a hand SQLite writer).</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call is spawned; no twin touches a real DB or runs dcc, msbuild, python, node or VS Code. The lane owner unions the helper manifests. Twinned list: TWINNED-h3.txt in this folder.</remarks>

interface

implementation

uses
  DLT.T4fs14.InitDependencyFacts,
  DLT.T4fs14.IndexStampFastPath,
  DLT.T4fs14.FreshDbNotes,
  DLT.T4fs14.InfoVerb,
  DLT.T4fs14.IndexPathRelative,
  DLT.T4fs14.MemberAccessRefs,
  DLT.T4fs14.IndexHalfreadGuard;

end.
