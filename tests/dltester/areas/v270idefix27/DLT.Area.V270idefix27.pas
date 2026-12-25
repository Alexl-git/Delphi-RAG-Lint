unit DLT.Area.V270idefix27;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-24 IDEFIX27: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v270idefix27": faults seen in the released 2.6.0 RAD Studio plugin (IDEFIX27, 2.7).</summary>

interface

implementation

uses
  DLT.V270idefix27.Register,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-24 IDEFIX27: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V270idefix27.Messages,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-24 IDEFIX27: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V270idefix27.AskTargets,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-25 IDEFIX27: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V270idefix27.WikiExamples,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-25 IDEFIX27: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V270idefix27.Dialogs;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-24 IDEFIX27: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.