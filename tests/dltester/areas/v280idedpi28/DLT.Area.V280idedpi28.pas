unit DLT.Area.V280idedpi28;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-25 IDEDPI28: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v280idedpi28": the plugin windows built in code scale with the display (IDEDPI28, 2.8).</summary>

interface

implementation

uses
  DLT.V280idedpi28.Diagnose,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-25 IDEDPI28: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V280idedpi28.Windows;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-25 IDEDPI28: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
