unit DLT.Area.V240purityg24b;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 v240 PURITYG24B: area manifest, listed by the tester program only

/// <summary>Area manifest "v240purityg24b": the purity stage scores a read-only file-system touch and a SQL read as
/// `?` (external input, not proven free), never as writing global state; a file write, delete, TStreamWriter or
/// Rewrite stays 'g' and side-effect-in-short-circuit still fires on it.</summary>

interface

implementation

uses
  DLT.V240purityg24b.FileRead;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
