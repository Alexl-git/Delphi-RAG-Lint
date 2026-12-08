unit DLT.Area.T3s5;  // dl:ok unit-used-by-no-unit@94ad -- REVIEWED 2026-12-05 DTEST3: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t3s5": DLTester twins of PowerShell runners (DTEST3 slice 5, 1.67: the long run_cyclefix_r1 / run_cyclefix_clause_edits runners, run_v166_AUTOFIX_A / B, run_v165_X16_comment_edit_guard). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). Every engine call of these twins is a spawned hermetic engine (DLT.T3s1.Common, DLT.T3s5.Common); no twin runs dcc or msbuild.</remarks>

interface

implementation

uses
  DLT.T3s5.CyclefixR1,
  DLT.T3s5.CyclefixClauseEdits,
  DLT.T3s5.AutofixA,
  DLT.T3s5.AutofixB,
  DLT.T3s5.X16CommentEditGuard;

end.