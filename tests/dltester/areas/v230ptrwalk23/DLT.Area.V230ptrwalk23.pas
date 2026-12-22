unit DLT.Area.V230ptrwalk23;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 PTRWALK23: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v230ptrwalk23": tests of the 2.3 lane PTRWALK23 (value-param-assigned on a by-value pointer
/// parameter walked with Inc / Dec; unused-loop-variable on a counted loop that advances a pointer each pass).</summary>

interface

implementation

uses
  DLT.V230ptrwalk23.Rules;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 PTRWALK23: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.