unit DLT.Area.Ps2601a;  // dl:ok unit-used-by-no-unit@cf08 -- REVIEWED 2026-12-23 PS26-01A: an area manifest is linked by DLTester1.dpr only, by design; its uses clause registers the twins

/// <summary>Area manifest "ps2601a": DLTester twins of run_flowengine_tests.ps1, run_vscode_engine_copy.ps1 and run_pascal_grammar_and_theme.ps1 (PS26-01A, 2.6). Twinned list: TWINNED.txt in this folder; label maps: PARITY.tsv and RED.tsv.</summary>
/// <remarks>Check-for-check twins: every assertion label the runners print (tests\dltester\parity\labels) is mapped by PARITY.tsv to a twin test and each twin has a RED row. No twin runs drag-lint.exe, opens a database or touches a real VS Code profile.</remarks>

interface

implementation

uses
  DLT.Ps2601a.FlowEngine,
  DLT.Ps2601a.VscodeEngineCopy,
  DLT.Ps2601a.PascalGrammarTheme;

end.
