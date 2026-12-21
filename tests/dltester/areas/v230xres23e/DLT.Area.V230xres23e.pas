unit DLT.Area.V230xres23e;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 XRES23E: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v230xres23e": receivers that are call / pointer / subscript result chains, inline
/// vars inferred from them and from literals, and built-in type helper heads (dotted, alias, two helpers).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V230xres23e.Chains,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 XRES23E: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V230xres23e.LibHelpers;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 XRES23E: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.