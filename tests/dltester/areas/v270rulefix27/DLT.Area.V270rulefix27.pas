unit DLT.Area.V270rulefix27;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-24 RULEFIX27: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v270rulefix27": the 2.7 lane RULEFIX27, shipped rules on their textbook case.</summary>

interface

implementation

uses
  DLT.V270rulefix27.Textbook;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-24 RULEFIX27: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
