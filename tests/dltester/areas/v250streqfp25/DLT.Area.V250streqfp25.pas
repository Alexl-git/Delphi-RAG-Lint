unit DLT.Area.V250streqfp25;  // dl:ok unit-used-by-no-unit@b599 -- REVIEWED 2026-12-23 v250 STREQFP25: area manifest, listed by the tester program only

/// <summary>Area manifest "v250streqfp25": on the no-index path string-equality-comparison stays silent when a side is an Integer-returning RTL call (Length / Pos / IndexOf) or member (Count / Length) or an all-caps named constant, and an inline `var X: T:= ...` is never a comparison; S1 = S2, S1 = literal, Trim(S1) = S2 and a nested Length(..) inside a string compare still fire.</summary>

interface

implementation

uses
  DLT.V250streqfp25.Streq;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
