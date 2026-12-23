unit DLT.Area.V240isowrite24;

/// <summary>Area manifest "v240isowrite24": tests of the 2.4 lane ISOWRITE24 (an isolated engine copy
/// refuses to write a database that a machine manifest names, on purge-locals, fb-snapshot,
/// refresh-findings and reconcile-project, explicit --db included).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V240isowrite24.Guard;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-22 ISOWRITE24: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.