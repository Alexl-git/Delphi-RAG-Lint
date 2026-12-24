unit DLT.Area.V260leakxfer26;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-24 LEAKXFER26: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v260leakxfer26": tests of the 2.6 lane LEAKXFER26 (object-leak and a callee that
/// takes ownership).</summary>

interface

implementation

uses
  DLT.V260leakxfer26.Rules;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 LEAKXFER26: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
