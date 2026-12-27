unit DLT.Area.V300FormV1;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-26 FORM-V1: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v300formv1": the layout model of a form (Form Check, 2.10).</summary>

interface

implementation

uses
  DLT.V300FormV1.Model,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-26 FORM-V1: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V300FormV1.Merge;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-26 FORM-V1: as above

end.
