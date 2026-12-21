unit DLT.Area.T210c212;  // dl:ok unit-used-by-no-unit@cfca -- REVIEWED 2026-12-20 R12: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t210c212": DLTester twins of the tests\lint-project PowerShell runners retired by lane R12 (2.1): the new twins of ref-type-rules, ui-thread-typed and quit-from-thread, plus the proof rows (PARITY / RED / TWINNED) of the six runners R12 retired (the other three twins live in t5bs1). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>Every engine call goes through DLT.T3s1.Common.</remarks>

interface

implementation

uses
  DLT.T210c212.RefTypeRules,
  DLT.T210c212.UiThreadTyped,
  DLT.T210c212.QuitFromThread;

end.
