unit DLT.Area.V170verifyedit;

/// <summary>Area manifest "v170verifyedit": tests of the 1.70 lane LSPV-4 (`verify-edit`: compile errors of an edited
/// unit and its dependants from DelphiLSP).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V170verifyedit.Verb;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-16 LSPV4: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.