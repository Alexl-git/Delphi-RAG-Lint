unit DLT.Area.Ps2514;  // dl:ok unit-used-by-no-unit@7e14 -- REVIEWED 2026-12-23 PS25-14: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "ps2514": DLTester twins of the scattered PowerShell runners of PS25-14 (tests\callresolve library cast / generic receiver bind, tests\lsp codeaction end-to-end, tests\textindex spikes, and the dcc64 half of tests\refactor\run_enum_helper). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>Every twin spawns the engine named by DLTESTER_ENGINE_EXE; the library twins read a COPY of the platform library (DL_PS2514_LIBRARY_DB).</remarks>

interface

implementation

uses
  DLT.Ps2514.LibraryBind,
  DLT.Ps2514.LspCodeAction,
  DLT.Ps2514.TextIndex,
  DLT.Ps2514.EnumHelperCompile;

end.
