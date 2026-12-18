unit DLT.Area.V170verifywrite;

/// <summary>Area manifest "v170verifywrite": tests of the 1.70 lane LSPV-2 (`--verify-edits`: rename and lint --fix ask
/// DelphiLSP about the new texts before they write them).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V170verifywrite.Verbs;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-16 LSPV2: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.