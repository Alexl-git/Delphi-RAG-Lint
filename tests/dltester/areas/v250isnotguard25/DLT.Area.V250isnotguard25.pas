unit DLT.Area.V250isnotguard25;  // dl:ok unit-used-by-no-unit@c202 -- REVIEWED 2026-12-23 ISNOTGUARD25: area manifest by design: the tester dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v250isnotguard25": unsafe-typecast-without-is honours the early-exit 'if X is not T then Exit/raise/Continue/Break' guard (2.5 ISNOTGUARD25).</summary>
/// <remarks>Run RED against the base engine and GREEN against the fixed one by setting DLTESTER_ENGINE_EXE.</remarks>

interface

implementation

uses
  DLT.V250isnotguard25.Rules;

end.
