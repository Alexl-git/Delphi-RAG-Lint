unit DLT.Area.V169ttrecon;

/// <summary>Area manifest "v169ttrecon": tests of the 1.69 lane TT-RECON-ENG (`repo reconcile`, repository schema 10).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V169ttrecon.Rule,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-12 TT-RECON-ENG: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169ttrecon.Verb;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-12 TT-RECON-ENG: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.