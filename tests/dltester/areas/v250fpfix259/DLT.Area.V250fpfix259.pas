unit DLT.Area.V250fpfix259;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 v250 FPFIX25-9: area manifest, listed by the tester program only

/// <summary>Area manifest "v250fpfix259": the .scm checker rules named in DLT.V250fpfix259.CheckerFp stay silent on their
/// documented false-positive shapes (empty begin..end then with else, bare if False toggle, plain-identifier IfThen,
/// WaitFor pacing a loop, Has factory returning a procedural type, bare inherited in an override, case labels 0/1/2,
/// data-only class, quoted TODO, colour / Category / Seed numbers, WriteLn in a console program, OutputDebugString in a
/// Trace routine, forward interface, the const defining Pi, non-visual list, Terminate / Halt in a form, F()(ctx),
/// the IDE .dpk header) and keep firing on each positive control.</summary>

interface

implementation

uses
  DLT.V250fpfix259.CheckerFp;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.