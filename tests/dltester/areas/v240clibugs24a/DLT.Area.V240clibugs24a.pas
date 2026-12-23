unit DLT.Area.V240clibugs24a;

/// <summary>Area manifest "v240clibugs24a": `query find --unit U` keeps only the symbols of unit U, and a bare
/// `query regions` (no --db, no --in) reads only the project index that holds the current folder.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V240clibugs24a.Cli;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-22 CLIBUGS24-A: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
