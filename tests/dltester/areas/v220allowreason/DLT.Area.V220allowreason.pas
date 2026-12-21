unit DLT.Area.V220allowreason;

/// <summary>Area manifest "v220allowreason": `allow --reason` stores a comma reason whole, warns on a stray positional, and replaces (not repeats) a reason it extends.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V220allowreason.Reason;  // dl:ok unused-unit-in-uses@610d -- REVIEWED 2026-12-21 LZ22-7: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
