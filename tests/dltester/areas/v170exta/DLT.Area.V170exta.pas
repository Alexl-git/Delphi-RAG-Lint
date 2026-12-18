unit DLT.Area.V170exta;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-16 EXT170-A: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v170exta": tests of the 1.70 lane EXT170-A (parameter order by position, built-in type
/// names against name-only matches, casts and init_deps, inline vars typed from library / helper results).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V170exta.Facts,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-16 EXT170-A: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V170exta.Opaque;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-16 EXT170-A: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
