unit DLT.Area.V170initdeps;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-18 INITDEPS: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v170initdeps": tests of the 1.70 lane INITDEPS (init_deps names the library unit
/// of a reference only the platform library resolves, instead of the '?' row).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V170initdeps.Facts;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 INITDEPS: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.