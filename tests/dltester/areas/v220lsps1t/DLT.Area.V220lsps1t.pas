unit DLT.Area.V220lsps1t;

/// <summary>Area manifest "v220lsps1t": the typefacts verb's two untested tails against the scripted stub language server --
/// the restart-once path (the server dies mid-session) and a non-compiling unit (null answers, no crash).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V220lsps1t.Tails;  // dl:ok unused-unit-in-uses@9fde -- REVIEWED 2026-12-21 LZ22-7: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
