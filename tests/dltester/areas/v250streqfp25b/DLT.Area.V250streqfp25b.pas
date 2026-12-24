unit DLT.Area.V250streqfp25b;  // dl:ok unit-used-by-no-unit@b599 -- REVIEWED 2026-12-23 v250 STREQFP25B: area manifest, listed by the tester program only

/// <summary>Area manifest "v250streqfp25b": on the no-index path string-equality-comparison stays silent when a Char is compared with a one-character literal (S[I] = '''', S[I] = 'x', Ch = 'x'); S1 = S2, S1[I] = S2, Ch = S2 and S1 = a two-character literal still fire.</summary>

interface

implementation

uses
  DLT.V250streqfp25b.Streq;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
