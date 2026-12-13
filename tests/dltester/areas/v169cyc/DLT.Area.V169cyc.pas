unit DLT.Area.V169cyc;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-12 v169 CYC169: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v169cyc": tests of lane CYC169 (1.69), the CYC-C rows C5 (type-unresolved on System-unit member types) and C8 (event assignment inside a `with` body) of `cycles --fix`.</summary>

interface

implementation

uses
  DLT.V169cyc.CyclefixWithBody;

end.
