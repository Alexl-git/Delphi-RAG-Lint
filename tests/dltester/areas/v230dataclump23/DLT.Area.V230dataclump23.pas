unit DLT.Area.V230dataclump23;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 DATACLUMP23: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v230dataclump23": data-clump and enum-explicit-values-no-rtti report one finding per site.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V230dataclump23.OneFinding;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 DATACLUMP23: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
