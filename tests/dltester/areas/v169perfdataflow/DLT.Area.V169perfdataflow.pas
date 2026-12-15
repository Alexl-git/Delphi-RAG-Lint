unit DLT.Area.V169perfdataflow;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-13 v169 PERF-DATAFLOW: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v169perfdataflow": tests of the 1.69 data-flow solver order fix (lane PERF-DATAFLOW) and the order independence of data_flows (lane PERF-DATAFLOW3).</summary>

interface

implementation

uses
  DLT.V169perfdataflow.SolverOrder,
  DLT.V169perfdataflow.OrderIndependence;

end.
