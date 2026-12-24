unit DLT.Area.V250ancestorfield25;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 ANCESTORFIELD25: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v250ancestorfield25": a type declared in an ANCESTOR class (and re-aliased in the
/// descendant) keeps its members' types, and an inherited method in another unit keeps its out positions.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V250ancestorfield25.NestedTypes;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 ANCESTORFIELD25: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.