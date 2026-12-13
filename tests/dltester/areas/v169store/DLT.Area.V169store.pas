unit DLT.Area.V169store;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-11 EXT169-STORE: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v169store": tests of the 1.69 lane EXT169-STORE (schema + writer items of
/// the 1.69 re-parse block).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V169store.AliasStore,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-11 EXT169-STORE: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169store.ClassRefLib,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-12 EXT169-STORE2: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169store.CondSelInact,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-13 EXT169-STORE2: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169store.DfmObjField,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-11 EXT169-STORE: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169store.E4w,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-12 EXT169-STORE2: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169store.FwRec2,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-12 EXT169-STORE2: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169store.FwRec3,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-12 EXT169-STORE2: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169store.IncQname;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-13 EXT169-STORE2: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
