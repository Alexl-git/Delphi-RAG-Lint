unit DLT.Area.ParityB;

/// <summary>Area manifest "parity", GATE-B half: parity rules P4 (real exe) and P5 (PowerShell-free)
/// plus the harness tests of DLT.Engine exe mode and the results counters (DTEST-PARITY PLAN.md 2.4).</summary>
/// <remarks>GATE-A's DLT.Area.Parity registers P1-P3 and P6-P8 from the same folder; this second
/// manifest keeps the two lanes off each other's files (GATE-AB-CONTRACT.txt, GATE-B note).</remarks>

interface

implementation

uses
  DLT.Parity.EngineMode,  // dl:ok unused-unit-in-uses@b04c -- REVIEWED 2026-12-08 GATE-B: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Parity.P4P5Gate;  // dl:ok unused-unit-in-uses@5188 -- REVIEWED 2026-12-08 GATE-B: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
