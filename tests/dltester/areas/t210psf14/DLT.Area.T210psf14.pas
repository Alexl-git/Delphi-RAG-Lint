unit DLT.Area.T210psf14;  // dl:ok unit-used-by-no-unit@ff12 -- REVIEWED 2026-12-20 PSF14: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t210psf14": DLTester twins of PowerShell runners (2.1 PS filler lane PSF14: tests\lint-project, tests\lsp). Twinned list and retirement proof: TWINNED.txt, PARITY.tsv, RED.tsv in this folder.</summary>
/// <remarks>Every engine call of these twins is a spawned engine (TT3.Go).</remarks>

interface

implementation

uses
  DLT.T210psf14.LintConfigTests,
  DLT.T210psf14.LintOutputParseTests,
  DLT.T210psf14.LspCodeaction,
  DLT.T210psf14.QuitFromThread,
  DLT.T210psf14.ReadNeverAssigned,
  DLT.T210psf14.ReadNeverAssignedTyped,
  DLT.T210psf14.T2Types,
  DLT.T210psf14.UiThreadTyped;

end.