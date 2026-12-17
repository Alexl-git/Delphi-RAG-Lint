unit DLT.Area.V169lspvgdk;

/// <summary>Area manifest "v169lspvgdk": tests of the 1.69 lane LSPV-GDK (GDK-1 text documents linked to units;
/// LSPV DelphiLSP diagnostics after an edit).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V169lspvgdk.TextDocIndex,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-14 LSPV-GDK: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169lspvgdk.TextDocGraph,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-14 LSPV-GDK: area manifest: fixture registration
  DLT.V169lspvgdk.SecretMask,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-16 MASK-169: area manifest: fixture registration
  DLT.V169lspvgdk.LspvDiag;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-14 LSPV-GDK: area manifest: fixture registration

end.