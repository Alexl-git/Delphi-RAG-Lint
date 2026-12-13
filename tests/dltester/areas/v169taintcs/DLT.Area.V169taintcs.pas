unit DLT.Area.V169taintcs;  // dl:ok unit-used-by-no-unit@4891 -- REVIEWED 2026-12-12 v169 TAINT-CS: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v169taintcs": tests of the 1.69 per-call-site taint summaries (lane TAINT-CS, G-66 slice 1).</summary>

interface

implementation

uses
  DLT.V169taintcs.CallSiteTaint;

end.
