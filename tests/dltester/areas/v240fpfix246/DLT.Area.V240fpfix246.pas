unit DLT.Area.V240fpfix246;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-22 v240 FPFIX24-6: area manifest, listed by the tester program only

/// <summary>Area manifest "v240fpfix246": side-effect-in-short-circuit skips a Boolean callee whose only proven effect
/// is a var / out parameter write (the parse chain) and still reports a callee that also writes a field or a global
/// or returns a non-Boolean; property-getter-with-effect skips a getter that only calls lazy-init routines and still
/// reports a getter that writes a second field or a global or calls an unguarded effectful routine.</summary>

interface

implementation

uses
  DLT.V240fpfix246.EffectFp;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
