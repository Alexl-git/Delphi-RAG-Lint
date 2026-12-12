unit DLT.Area.V169resa;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-11 EXT169-RES-A: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v169resa": tests of the 1.69 lane EXT169-RES-A (resolver typing items of the
/// 1.69 re-parse block).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V169resa.Closes,  // dl:ok unused-unit-in-uses@effd -- REVIEWED 2026-12-11 EXT169-RES-A: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169resa.Rows,  // dl:ok unused-unit-in-uses@9aa3 -- REVIEWED 2026-12-11 EXT169-RES-A: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169resa.Index;  // dl:ok unused-unit-in-uses@e20f -- REVIEWED 2026-12-11 EXT169-RES-A: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.