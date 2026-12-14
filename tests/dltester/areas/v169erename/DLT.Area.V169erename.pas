unit DLT.Area.V169erename;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-13 E-RENAME-RESIDUE: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v169erename": tests of the 1.69 lane E-RENAME-RESIDUE (element typing through
/// generic containers: type-argument substitution in the resolver / library oracle).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V169erename.Generic2,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-13 E-RENAME-RESIDUE: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169erename.Rows;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-13 E-RENAME-RESIDUE: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
