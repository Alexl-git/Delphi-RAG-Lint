unit DLT.Area.V240streqfp24;  // dl:ok unit-used-by-no-unit@b598 -- REVIEWED 2026-12-23 v240 STREQFP24: area manifest, listed by the tester program only

/// <summary>Area manifest "v240streqfp24": string-equality-comparison stays silent when a side is a local or parameter holding a grammar node type (assigned from .NodeType, or named *NodeType); two user strings, a record member = literal and a string that merely shares the name Kind still fire.</summary>

interface

implementation

uses
  DLT.V240streqfp24.Streq;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
