unit DLT.Area.V171factspeed;

/// <summary>Area manifest "v171factspeed": tests of the 1.71 lane FACTSPEED (the first write of a
/// file's fact rows; the per-file memos of the facts analyses).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V171factspeed.FirstWrite;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-20 FACTSPEED: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
