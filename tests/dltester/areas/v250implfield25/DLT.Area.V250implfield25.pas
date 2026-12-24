unit DLT.Area.V250implfield25;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 IMPLFIELD25: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v250implfield25": tests of the 2.5 lane IMPLFIELD25 (public-writable-field skips classes
/// declared in the implementation section).</summary>

interface

implementation

uses
  DLT.V250implfield25.Rules;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 IMPLFIELD25: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
