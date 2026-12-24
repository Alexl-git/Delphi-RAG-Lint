unit DLT.Area.V250useafterfree25;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 USEAFTERFREE25: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v250useafterfree25": tests of the 2.5 lane USEAFTERFREE25 (use-after-free refill rule shared
/// with double-free).</summary>

interface

implementation

uses
  DLT.V250useafterfree25.Rules;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 USEAFTERFREE25: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
