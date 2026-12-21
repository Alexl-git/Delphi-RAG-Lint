unit DLT.Area.V220isoguard;

/// <summary>Area manifest "v220isoguard": tests of the 2.2 lane ISOGUARD (fail-closed "isolated" key;
/// a stray engine copy never WRITES a db that a defaults file chose).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V220isoguard.Guard;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 ISOGUARD: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
