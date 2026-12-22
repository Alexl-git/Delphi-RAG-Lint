unit DLT.Area.V220perf22c;

/// <summary>Area manifest "v220perf22c": tests of the 2.2 lane PERF22C (the one-file library update floor, second
/// pass: the purity scope / scan reads, the indirect-edge point queries, the dispatch file probe).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V220perf22c.RawReads;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 PERF22C: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
