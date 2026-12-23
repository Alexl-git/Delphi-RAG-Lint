unit DLT.Area.V240fptails24;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 v240 FPTAILS24: area manifest, listed by the tester program only

/// <summary>Area manifest "v240fptails24": used-before-assignment reports a read after `if C then case .. end else
/// case .. end` as the case-without-else hint (not the may-warning) when each branch settles the variable except
/// that a case has no else, and still warns when a branch leaves an arm unsettled or the if has no else;
/// side-effect-in-short-circuit skips a callee whose only proven effect is a memo-field write and still reports one
/// that also writes an unguarded field or calls an effectful routine.</summary>

interface

implementation

uses
  DLT.V240fptails24.TailFp;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
