unit DLT.Area.V250fpfix26a;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 FPFIX26-A: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v250fpfix26a": tests of the 2.5 lane FPFIX26-A (FP floor: loop-var-after-loop,
/// create-inside-try, property-references-itself, referenced-never-set, message-chain, out-param-not-set,
/// object-leak, loop-control-flag, split-variable).</summary>

interface

implementation

uses
  DLT.V250fpfix26a.Rules;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 FPFIX26-A: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.