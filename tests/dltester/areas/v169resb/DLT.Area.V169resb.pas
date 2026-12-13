unit DLT.Area.V169resb;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-12 EXT169-RES-B: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v169resb": tests of the 1.69 lane EXT169-RES-B (library / COND-SEL copy binding
/// items of the 1.69 re-parse block).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V169resb.Copies,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-12 EXT169-RES-B: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169resb.Rows;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-12 EXT169-RES-B: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
