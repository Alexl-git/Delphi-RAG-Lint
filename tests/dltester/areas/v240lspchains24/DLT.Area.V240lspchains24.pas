unit DLT.Area.V240lspchains24;

/// <summary>Area manifest "v240lspchains24": `typefacts --sites chains` and the lsp-edges owner screen (2.4).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V240lspchains24.Sites,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-22 LSPCHAINS24: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V240lspchains24.OwnerScreen;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-22 LSPCHAINS24: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
