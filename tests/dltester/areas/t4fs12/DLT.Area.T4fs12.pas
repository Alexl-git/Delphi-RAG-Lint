unit DLT.Area.T4fs12;

/// <summary>Area manifest "t4fs12" (helper h2): DLTester twins of runners of DTEST4F slice 12 (1.68, under the parity gate): the library-resolve runners (resolve key, gate honours config, readiness, resolve marker, sibling platform guard), the lint-all corrupt-library degrade and the index section summary reconcile runner.</summary>
/// <remarks>Every engine call is a spawned private-engine process on scratch fixtures; no real DB is opened (the library DBs are indexed from fixtures). Twinned list: TWINNED-h2.txt in this folder; the lane owner unions the helper manifests.</remarks>

interface

implementation

uses
  DLT.T4fs12.IndexSectionSummaryReconciles,
  DLT.T4fs12.LibraryGateHonoursConfig,
  DLT.T4fs12.LibraryReadiness,
  DLT.T4fs12.LibraryResolveKey,
  DLT.T4fs12.LibraryResolveMarker,
  DLT.T4fs12.LibrarySiblingPlatformGuard,
  DLT.T4fs12.LintallCorruptLibrary;

end.