unit DLT.Area.T4fs12;

/// <summary>Area manifest "t4fs12": DLTester twins of runners of DTEST4F slice 12 (1.68/1.69, under the parity gate): the manifest / convert-apply pas_uses / proptree runners redesigned onto scratch fixtures and scratch library copies. Twinned list: TWINNED-h3.txt in this folder (helper h3).</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). The platform library DB is only ever copied (one scratch copy per process); the engine never sees a real DB. Helper h3's units: run_manifest, run_pas_uses_with_members and the four run_proptree_* runners (cache_equivalence, duplicate_copy_guard, framework_anchor, output_speed).</remarks>

interface

implementation

uses
  DLT.T4fs12.Manifest,
  DLT.T4fs12.PasUsesWithMembers,
  DLT.T4fs12.ProptreeCacheEquivalence,
  DLT.T4fs12.ProptreeDuplicateCopyGuard,
  DLT.T4fs12.ProptreeFrameworkAnchor,
  DLT.T4fs12.ProptreeOutputSpeed;

end.
