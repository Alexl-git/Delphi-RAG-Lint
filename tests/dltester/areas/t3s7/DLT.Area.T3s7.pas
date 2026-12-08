unit DLT.Area.T3s7;  // dl:ok unit-used-by-no-unit@ef7f -- REVIEWED 2026-12-05 DTEST3: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t3s7": DLTester twins of PowerShell runners (DTEST3 slice 7, 1.67: run_fieldrepo_lookup_filtered_rule, run_doc_p3_idempotency_sweep, run_shared_unit_staleness, run_v152_XCONST_fix (PARTIAL), run_doc_p3_preserve_tags). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call of these twins is a spawned engine (DLT.T3s1.Common TT3.Go); no twin runs dcc or msbuild.</remarks>

interface

implementation

uses
  DLT.T3s7.FieldrepoLookupFilteredRule,
  DLT.T3s7.DocP3IdempotencySweep,
  DLT.T3s7.SharedUnitStaleness,
  DLT.T3s7.V152XconstFix,
  DLT.T3s7.DocP3PreserveTags;

end.