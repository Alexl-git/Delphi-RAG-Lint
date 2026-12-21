unit DLT.Area.V230fpfix23b;  // dl:ok unit-used-by-no-unit@b598 -- REVIEWED 2026-12-21 v230 FPFIX23B: area manifest, listed by the tester program only

/// <summary>Area manifest "v230fpfix23b": two false-positive shapes of the 2.2 self-run. string-equality-comparison no
/// longer fires on a grammar-tag `.NodeType` compare or on the empty literal; side-effect-in-short-circuit no longer
/// reports a routine whose only recorded witness is a gap in the proof (an unbound or no-facts callee).</summary>

interface

implementation

uses
  DLT.V230fpfix23b.RuleFps;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.