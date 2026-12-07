unit DLT.Area.T4fs1;  // dl:ok unit-used-by-no-unit@cd01 -- REVIEWED 2026-12-06 DTEST4F: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4fs1": DLTester twins of runners of DTEST4F slice 1 (1.68/1.69; blocked by a real DB, the lsp / serve stdio protocol, python, node or a VS Code profile). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call is spawned; stdio sessions use DLT.T4f.Common; no twin touches a real DB, runs dcc, msbuild, python, node or VS Code.</remarks>

interface

implementation

uses
  DLT.T4fs1.FindCallersKindBlind,
  DLT.T4fs1.FlowTyperefNotARead,
  DLT.T4fs1.HoverCallsite,
  DLT.T4fs1.CompletionDetailTypeGuard,
  DLT.T4fs1.ConstAndTypeDetailGuard,
  DLT.T4fs1.CompletionMemberGuard,
  DLT.T4fs1.AutocreateProjectDb,
  DLT.T4fs1.DbselectAllLibrarySections,
  DLT.T4fs1.HoverBundleGuard,
  DLT.T4fs1.ForwardStubIsNotAClass,
  DLT.T4fs1.ConcatInLoopTypeAwareLsp,
  DLT.T4fs1.ExceptionUnitWriter,
  DLT.T4fs1.ExplicitDbStrict,
  DLT.T4fs1.CondDoc,
  DLT.T4fs1.CondRead,
  DLT.T4fs1.ExtractorVersionGuard;

end.
