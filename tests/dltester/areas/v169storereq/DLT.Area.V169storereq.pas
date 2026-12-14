unit DLT.Area.V169storereq;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-13 STORE-REQ: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v169storereq": tests of the 1.69 lane STORE-REQ (the store requests of
/// FORMS-REACH-2 R1-R4 and CLI168-B 150-IC-3).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V169storereq.Facts,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-13 STORE-REQ: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169storereq.HookForms,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-13 STORE-REQ: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169storereq.SetNullGuard;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-13 STORE-REQ: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
