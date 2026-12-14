unit DLT.Area.V169ttgrid;

/// <summary>Area manifest "v169ttgrid": tests of the 1.69 lane TT-GRID-EVENTS (read-dfm stores the event code of a
/// dataset-home grid column).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V169ttgrid.Events;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-14 TT-GRID-EVENTS: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
