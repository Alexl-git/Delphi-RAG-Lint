unit DLT.Area.V170extb;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-17 EXT170-B: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v170extb": tests of the 1.70 lane EXT170-B (inferred types of inline and for-in
/// variables, .dfm objects of a form class with a forward declaration).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V170extb.Infer;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-17 EXT170-B: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
