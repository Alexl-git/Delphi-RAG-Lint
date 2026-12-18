unit DLT.Area.V170cfgiso;

/// <summary>Area manifest "v170cfgiso": tests of the 1.70 lane CFGISOLATE ("isolated": true in an
/// engine's own drag-lint.json; library Studio default settings.studio / newest installed BDS).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V170cfgiso.Isolation;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 CFGISOLATE: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
