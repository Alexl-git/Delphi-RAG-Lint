unit DLT.Area.T4fs19;

/// <summary>Area manifest "T4fs19": DLTester twins of runners of DTEST4F slice 19, helper h2 (1.68; check-for-check twins under the parity gate: happens-before presets, per-owner engine holds, update-orm legacy regions, concurrent lint-tests staging, AST-fix and FP-F3 oracle fixtures). Twinned list: TWINNED-h2.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery. Every engine call is spawned; part B of the hold twin and the lint-tests twin spawn the PowerShell scripts they test; no twin touches a real DB, runs dcc, msbuild, python, node or VS Code.</remarks>

interface

implementation

uses
  DLT.T4fs19.AstFixes,
  DLT.T4fs19.Fpf3Oracle,
  DLT.T4fs19.Ormt2e,
  DLT.T4fs19.Hb6,
  DLT.T4fs19.HoldOwners,
  DLT.T4fs19.LintConcurrent;

end.
