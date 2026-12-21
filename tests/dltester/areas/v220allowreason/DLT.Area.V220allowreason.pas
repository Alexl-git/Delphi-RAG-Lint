unit DLT.Area.V220allowreason;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 ALLOWREASON: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v220allowreason": `allow --reason` stores a comma reason whole, warns on a stray positional, and replaces (not repeats) a reason it extends.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V220allowreason.Reason;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 ALLOWREASON: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
