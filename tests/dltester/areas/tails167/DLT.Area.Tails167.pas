unit DLT.Area.Tails167;  // dl:ok unit-used-by-no-unit@db06 -- REVIEWED 2026-12-05 TAILS167: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "tails167": tests of the 1.67 tail fixes (lane TAILS167) that have no
/// older area of their own.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.Tails167.PurityStamp,  // dl:ok unused-unit-in-uses@d0c5 -- REVIEWED 2026-12-05 TAILS167: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Tails167.DotDefault;  // dl:ok unused-unit-in-uses@72c1 -- REVIEWED 2026-12-05 TAILS167: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
