unit DLT.Area.T4bs3;  // dl:ok unit-used-by-no-unit@816b -- REVIEWED 2026-12-06 DTEST4B: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4bs3": DLTester twins of PowerShell runners (DTEST4B slice 3, 1.68: run_raise_handle_types .. run_uses_movable_member_only). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call of these twins is a spawned engine (DLT.T3s1.Common).</remarks>

interface

implementation

uses
  DLT.T4bs3.UsesMovableMemberOnly,
  DLT.T4bs3.UsesAuditIncludeAnchor,
  DLT.T4bs3.UsesAuditIncludeSuffix,
  DLT.T4bs3.SqlJsonCapReported,
  DLT.T4bs3.SqlQuotedIdentifiers,
  DLT.T4bs3.SqlColumnPosition,
  DLT.T4bs3.RequiredTextPrefilter;

end.