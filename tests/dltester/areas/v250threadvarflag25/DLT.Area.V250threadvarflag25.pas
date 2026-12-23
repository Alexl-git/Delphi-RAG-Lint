unit DLT.Area.V250threadvarflag25;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 v250 THREADVARFLAG25: area manifest, listed by the tester program only

/// <summary>Area manifest "v250threadvarflag25": the indexer marks a unit variable declared in a `threadvar` block
/// with symbols.directives = 'threadvar' (from the parse tree, so a threadvar keyword in the active branch of a
/// conditional block counts and a commented one does not), and the purity stage's memo-cache exemption reads that
/// flag instead of scanning the source text.</summary>

interface

implementation

uses
  DLT.V250threadvarflag25.Flag;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
