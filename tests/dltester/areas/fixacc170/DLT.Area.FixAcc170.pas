unit DLT.Area.FixAcc170;

/// <summary>Area manifest "fixacc170": tests of the 1.70 lane FIXACC (defects found by the
/// ACCEPT-170 acceptance run: the .dpr entry point's build vs the .dproj beside it).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.FixAcc170.DprSiblingBuild;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 FIXACC: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
