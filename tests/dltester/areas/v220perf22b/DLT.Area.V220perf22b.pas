unit DLT.Area.V220perf22b;

/// <summary>Area manifest "v220perf22b": tests of the 2.2 lane PERF22B (the one-file library update floor:
/// the purity stage's whole-index reads and the dispatch stage's reads).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V220perf22b.BulkReads;  // dl:ok unused-unit-in-uses@a8b1 -- REVIEWED 2026-12-21 PERF22B: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
