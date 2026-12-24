unit DLT.Area.V250puritymemo25;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 v250 PURITYMEMO25: area manifest, listed by the tester program only

/// <summary>Area manifest "v250puritymemo25": the purity stage does not score as a write a cache fill guarded by a
/// sentinel test of the same variable (tri-state probe, sentinel constant, tried flag, unit-level lazy singleton).
/// Positive controls keep 's' / 'g'.</summary>

interface

implementation

uses
  DLT.V250puritymemo25.MemoSentinel;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
