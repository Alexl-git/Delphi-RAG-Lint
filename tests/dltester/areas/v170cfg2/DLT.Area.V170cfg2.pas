unit DLT.Area.V170cfg2;

/// <summary>Area manifest "v170cfg2": tests of the 1.70.1 lane CFG2 (manifest round-trip of the
/// isolation keys; library section default Studio chain).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V170cfg2.Tests;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 CFG2: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.