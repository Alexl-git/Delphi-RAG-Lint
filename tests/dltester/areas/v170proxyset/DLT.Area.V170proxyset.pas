unit DLT.Area.V170proxyset;

/// <summary>Area manifest "v170proxyset": tests of the 1.70 lane PROXY-SETTINGS (`lsp --proxy` gives DelphiLSP the
/// project settings RAD Studio does not send to a registered server).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V170proxyset.Make,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-31 LSP316: area manifest: fixture registration
  DLT.V170proxyset.Live,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-16 PROXYSET: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V170proxyset.Feed;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-16 PROXYSET: area manifest: fixture registration

end.
