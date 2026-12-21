unit DLT.Area.V220lsps8;

/// <summary>Area manifest "v220lsps8": tests of type facts on save (lsp --proxy --typefacts-on-save) against the scripted stub
/// language server: a didSave makes the proxy ask its own DelphiLSP for the saved unit's doubtful sites and write the sidecar.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V220lsps8.OnSave;  // dl:ok unused-unit-in-uses@9c4d -- REVIEWED 2026-12-21 LSPS8: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
