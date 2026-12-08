unit DLT.Area.T4gs2;  // dl:ok unit-used-by-no-unit@4891 -- REVIEWED 2026-12-07 INT-MERGE2: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4gs2": DLTester twins of PowerShell runners (DTEST4G slice 2, 1.68: sql_reads_multiline_add .. uses_fix_include_skip (6 runners reassigned from DTEST4B s3)). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T4gs2.SqlReadsMultilineAdd,
  DLT.T4gs2.TypePrefixExceptionAncestor,
  DLT.T4gs2.TypePrefixExceptionNoDb,
  DLT.T4gs2.UseEdgesBareWrite,
  DLT.T4gs2.UsesDepsTabContract,
  DLT.T4gs2.UsesFixIncludeSkip;

end.
