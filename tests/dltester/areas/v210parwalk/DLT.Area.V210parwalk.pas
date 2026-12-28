unit DLT.Area.V210parwalk;

/// <summary>Area manifest "v210parwalk": tests of the 2.1 lanes PARWALK / PARWALK2 (extraction workers).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V210parwalk.HeapPool,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-28 INT31: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V210parwalk.Workers;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-20 PARWALK2: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.