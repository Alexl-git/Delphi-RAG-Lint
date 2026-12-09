unit DLT.Area.T4fs11;  // dl:ok unit-used-by-no-unit@c202 -- REVIEWED 2026-12-09 DTEST4F: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4fs11": DLTester twins of runners of DTEST4F slice 11 (1.68/1.69, under the parity gate): fixture-hermetic runners redesigned onto scratch folders / scratch DBs. Twinned list: TWINNED-h1.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call is a spawned process on a scratch DB; no twin touches a real DB, runs dcc, msbuild, python, node or VS Code.</remarks>

interface

implementation

uses
  DLT.T4fs11.CliF1CopyPeers,
  DLT.T4fs11.CliFollowupsGuard,
  DLT.T4fs11.CondLibver,
  DLT.T4fs11.ConvertBookSplit,
  DLT.T4fs11.ConvertLazyPaths,
  DLT.T4fs11.ConvertLinkCast,
  DLT.T4fs11.CqLibraryDefaults,
  DLT.T4fs11.CtorDtorKindGuard,
  DLT.T4fs11.CyclefixB1Memberwrite,
  DLT.T4fs11.CyclefixC1Guarded,
  DLT.T4fs11.CyclefixC7Typecast,
  DLT.T4fs11.CyclefixInstmethod,
  DLT.T4fs11.CyclefixMetaclassInitorder,
  DLT.T4fs11.CyclefixR2,
  DLT.T4fs11.DocapplyY10ReindexFacts,
  DLT.T4fs11.DocapplyY10SharedConverge,
  DLT.T4fs11.DocapplyY9Excluderoots,
  DLT.T4fs11.LazyFixtures,
  DLT.T4fs11.MarkerSpan,
  DLT.T4fs11.PathSeparatorGuard,
  DLT.T4fs11.ResolverAdviceForm;

end.
