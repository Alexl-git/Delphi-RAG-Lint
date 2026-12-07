unit DLT.Area.L4ps;  // dl:ok unit-used-by-no-unit@9c15 -- REVIEWED 2026-12-07 L4-PRODSMALL-167: area manifest by design: linked by the tester dpr so the uses' initialization registers the DUnitX fixtures

/// <summary>Area manifest "l4ps": tests of lane L4-PRODSMALL-167 (small product fixes).</summary>

interface

implementation

uses
  DLT.L4ps.CrossUnitLeak,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-07 L4-PRODSMALL-167: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.L4ps.CsvEncoding;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-07 L4-PRODSMALL-167: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.