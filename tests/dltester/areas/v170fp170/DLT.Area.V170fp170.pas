unit DLT.Area.V170fp170;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-18 FP170: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v170fp170": tests of the 1.70 lane FP170 (a type name no unit in scope declares is
/// not bound to an implementation-section type of another unit, nor past a library type the unit sees; a conditional copy binds the same whatever the .dpr lists).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V170fp170.Facts;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 FP170: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.