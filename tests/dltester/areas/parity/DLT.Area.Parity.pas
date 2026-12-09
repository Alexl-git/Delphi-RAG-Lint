unit DLT.Area.Parity;

/// <summary>Area manifest "parity": the mechanical parity gate of the DTEST-PARITY plan (section 2.4).</summary>
/// <remarks>GATE-A owns P1, P2, P3, P6, P7 and P8 (DLT.Parity.Core, DLT.Parity.Gate); lane GATE-B appends its
/// P4 / P5 unit(s) to this uses clause (append-only). The data lives in tests\dltester\parity\ and in each
/// area's PARITY.tsv / RED.tsv / TWINNED.txt.</remarks>

interface

implementation

uses
  DLT.Parity.Gate;

end.
