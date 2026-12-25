unit DLT.Area.V280json28;

/// <summary>Area manifest "v280json28": under --json stdout is exactly one JSON document, for every verb.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): the lane that owns the area edits only the files under its folder.</remarks>

interface

implementation

uses
  DLT.V280json28.Stdout,  // dl:ok unused-unit-in-uses -- area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V280json28.Documents;  // dl:ok unused-unit-in-uses -- area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
