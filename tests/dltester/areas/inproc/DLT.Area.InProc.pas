unit DLT.Area.InProc;  // dl:ok unit-used-by-no-unit@82c5 -- REVIEWED 2026-12-04 INT-166: area manifest -- DLTester1.dpr links it for its initialization (DUnitX fixture registration), like every DLT.Area unit

/// <summary>Area manifest "inproc" (1.66 INPROC): links the in-process state-leak tests.</summary>

interface

implementation

uses
  DLT.InProc.State;  // dl:ok unused-unit-in-uses@1d56 -- REVIEWED 2026-12-03 INPROC: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
