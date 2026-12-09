unit DLT.Area.T4fS10;  // dl:ok unit-used-by-no-unit@s10a1 -- REVIEWED 2026-12-09 DTEST4F: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4fS10": DLTester twins of runners of DTEST4F slice S10 (1.68/1.69; real-DB / registry / project-copy runners redesigned onto scratch fixture DBs). Twinned list: TWINNED-h1.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call is spawned on a private engine copy; no twin touches a real DB, runs dcc, msbuild, python, node or VS Code.</remarks>

interface

implementation

uses
  DLT.T4fS10.Findoc,
  DLT.T4fS10.CondSelect,
  DLT.T4fS10.LintDirSkipsBeforeParse,
  DLT.T4fS10.ExtResTails,
  DLT.T4fS10.Tails167Lint;

end.
