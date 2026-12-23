unit DLT.Area.V240purityg24;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 v240 PURITYG24: area manifest, listed by the tester program only

/// <summary>Area manifest "v240purityg24": the purity stage does not score a write to a routine-private memo cache
/// (an implementation-section unit variable or threadvar that only this routine references, read in a
/// `then Exit(<cached value>)` hit before it is written) as writing global state; a shared global, an
/// interface-section variable and a private counter whose early exit returns no cached value stay 'g'.</summary>

interface

implementation

uses
  DLT.V240purityg24.MemoCache;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
