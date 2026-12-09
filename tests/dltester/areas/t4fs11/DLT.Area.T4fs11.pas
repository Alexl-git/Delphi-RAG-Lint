unit DLT.Area.T4fs11;

/// <summary>Area manifest "t4fs11" (helper h2): DLTester twins of runners of DTEST4F slice 11 (1.68/1.69, under the parity gate): the cli-follow-ups, COND-LIBVER, document excludeRoots, convert link-cast, convert book-split and convert lazy-paths runners.</summary>
/// <remarks>Every engine call is a spawned private-engine process on scratch fixtures; the library DB is only read as a scratch copy. Twinned list: TWINNED-h2.txt in this folder; the lane owner unions the helper manifests.</remarks>

interface

implementation

uses
  DLT.T4fs11.DocapplyY9Excluderoots,
  DLT.T4fs11.CliFollowupsGuard,
  DLT.T4fs11.CondLibver,
  DLT.T4fs11.ConvertBookSplit,
  DLT.T4fs11.ConvertLazyPaths,
  DLT.T4fs11.ConvertLinkCast;

end.