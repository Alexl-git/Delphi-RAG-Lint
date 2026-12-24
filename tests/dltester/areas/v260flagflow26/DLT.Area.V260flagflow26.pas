unit DLT.Area.V260flagflow26;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-24 FLAGFLOW26: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v260flagflow26": tests of the 2.6 lane FLAGFLOW26 (flag-to-assignment correlation of
/// not-assigned-interface and out-param-not-set).</summary>

interface

implementation

uses
  DLT.V260flagflow26.Rules;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 FLAGFLOW26: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
