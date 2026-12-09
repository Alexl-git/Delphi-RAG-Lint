unit DLT.Area.T4fs15;  // dl:ok unit-used-by-no-unit@c202 -- REVIEWED 2026-12-09 DTEST4F: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "T4fs15": DLTester twins of runners of DTEST4F slice 15 (1.68 parity gate; check-for-check twins of the python / sqlite / proptree runners).</summary>
/// <remarks>Helper h3 units; the lane owner unions the helper manifests. No twin touches a real DB, runs dcc, msbuild, python, node or VS Code.</remarks>

interface

implementation

uses
  DLT.T4fs15.PropAccessMigrate,
  DLT.T4fs15.ResolverNoteNamesVersions,
  DLT.T4fs15.PurityStorage,
  DLT.T4fs15.PropAccessExtract,
  DLT.T4fs15.SchemaReadCompat,
  DLT.T4fs15.ReadonlyConcurrencyGuard,
  DLT.T4fs15.ProptreeAncestorClimb;

end.
