unit DLT.Area.V220lsps01;

/// <summary>Area manifest "v220lsps01": tests of the 2.2 typefacts slices S0 (hover-reply parser on recorded DelphiLSP
/// answers) and S1 (the typefacts verb against the scripted stub language server).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V220lsps01.HoverParse,  // dl:ok unused-unit-in-uses@eba0 -- REVIEWED 2026-12-21 LZ22-7: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V220lsps01.Verb;        // dl:ok unused-unit-in-uses@ab1e -- REVIEWED 2026-12-21 LZ22-7: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
