unit DLT.Area.V250streqtok25;  // dl:ok unit-used-by-no-unit@b599 -- REVIEWED 2026-12-23 v250 STREQTOK25: area manifest, listed by the tester program only

/// <summary>Area manifest "v250streqtok25": string-equality-comparison stays silent when a variable named Tok / Token (or *Tok / *Token) is compared with a string literal (a case-exact lexer token); S1 = S2, a user string named Name, and a Tok compared with another variable still fire.</summary>

interface

implementation

uses
  DLT.V250streqtok25.Streq;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
