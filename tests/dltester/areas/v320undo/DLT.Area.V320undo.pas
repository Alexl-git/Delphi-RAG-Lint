unit DLT.Area.V320undo;

/// <summary>Area manifest "v320undo": what takes a change back works on the files of its own folder and deletes nothing it did not restore (2.20).</summary>
/// <remarks>New tests, not twins of a PowerShell runner.</remarks>

interface

implementation

uses
  DLT.V320undo.Journal,  // dl:ok unused-unit-in-uses -- REVIEWED 2027-01-01 UNDO320: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V320undo.Records,  // dl:ok unused-unit-in-uses -- REVIEWED 2027-01-01 UNDO320: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V320undo.Ghost;  // dl:ok unused-unit-in-uses -- REVIEWED 2027-01-01 UNDO320: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
