unit DLT.Area.V250fpfix253;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 FPFIX25-3: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v250fpfix253": tests of the 2.5 lane FPFIX25-3 (FP floor, FlowChecks + DeadCodeChecks
/// rules: overwrite-before-read, unused-parameter, double-free, default-encoding-io, destructor-without-override,
/// case-with-too-few-branches).</summary>

interface

implementation

uses
  DLT.V250fpfix253.Rules;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 FPFIX25-3: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
