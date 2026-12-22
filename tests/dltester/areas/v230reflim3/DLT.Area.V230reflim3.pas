unit DLT.Area.V230reflim3;

/// <summary>Area manifest "v230reflim3": extract-superclass into an existing unit whose implementation uses already
/// lists a unit the pulled code needs only in its bodies (planned, no interface-uses refusal).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V230reflim3.Superclass;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 REFLIM3: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
