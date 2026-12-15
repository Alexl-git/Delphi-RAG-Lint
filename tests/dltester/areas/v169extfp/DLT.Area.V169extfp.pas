unit DLT.Area.V169extfp;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-15 EXT-FP: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v169extfp": tests of the 1.69 lane EXT-FP (duplicate-global-decl body compare,
/// read-never-assigned sibling writes).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V169extfp.DupBodies,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-15 EXT-FP: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169extfp.SiblingWrites;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-15 EXT-FP: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
