unit DLT.Area.V280ask28;

/// <summary>Area manifest "v280ask28": `ask --json`, overload selectors, exit codes of the query verbs, a --db that is
/// not there.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): the lane that owns the area edits only the files under its folder.</remarks>

interface

implementation

uses
  DLT.V280ask28.DbArg,  // dl:ok unused-unit-in-uses -- area manifest: linked for the unit's initialization
  DLT.V280ask28.ExitCodes,  // dl:ok unused-unit-in-uses -- area manifest: linked for the unit's initialization
  DLT.V280ask28.AskJson,  // dl:ok unused-unit-in-uses -- area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V280ask28.Overloads;  // dl:ok unused-unit-in-uses -- the same

end.
