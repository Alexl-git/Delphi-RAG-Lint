unit DLT.Area.Parity;  // dl:ok unit-used-by-no-unit@24be -- REVIEWED 2026-12-08 GATE-A: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "parity": the mechanical parity gate of the DTEST-PARITY plan (section 2.4).</summary>
/// <remarks>GATE-A owns P1, P2, P3, P6, P7 and P8 (DLT.Parity.Core, DLT.Parity.Gate); lane GATE-B appends its
/// P4 / P5 unit(s) to this uses clause (append-only). The data lives in tests\dltester\parity\ and in each
/// area's PARITY.tsv / RED.tsv / TWINNED.txt.</remarks>

interface

implementation

uses
  DLT.Parity.Gate,  // dl:ok unused-unit-in-uses@c3e5 -- REVIEWED 2026-12-08 GATE-A: area manifest: linked for the units initialization (DUnitX fixture registration)
  DLT.Parity.EngineMode,  // dl:ok unused-unit-in-uses@b04c -- REVIEWED 2026-12-08 GATE-B: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Parity.P4P5Gate;  // dl:ok unused-unit-in-uses@5188 -- REVIEWED 2026-12-08 GATE-B: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
