unit DLT.Area.V230memoex23;  // dl:ok unit-used-by-no-unit@b598 -- REVIEWED 2026-12-21 v230 MEMOEX23: area manifest, listed by the tester program only

/// <summary>Area manifest "v230memoex23": side-effect-in-short-circuit exempts a memo chain (every write is cache
/// state the routine tests first; every callee pure or a memo) and still reports a memo that also writes elsewhere.</summary>

interface

implementation

uses
  DLT.V230memoex23.MemoChain;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
