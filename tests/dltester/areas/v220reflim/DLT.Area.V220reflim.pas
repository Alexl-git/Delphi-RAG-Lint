unit DLT.Area.V220reflim;

/// <summary>Area manifest "v220reflim": extract-superclass for generic, nested and helper classes and a base class in a
/// new unit (F17), and create-overload's heritage walk through the library index (F14).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V220reflim.Superclass,  // dl:ok unused-unit-in-uses@2ab9 -- REVIEWED 2026-12-21 REFLIM: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V220reflim.Overload;  // dl:ok unused-unit-in-uses@f0bc -- REVIEWED 2026-12-21 REFLIM: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.