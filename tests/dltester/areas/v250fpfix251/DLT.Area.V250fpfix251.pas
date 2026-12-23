unit DLT.Area.V250fpfix251;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 FPFIX25-1: area manifest by design: the tester dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v250fpfix251": FP-floor rule fixes of group G1 (AstChecks + CloneChecks), one false-positive shape per rule silenced with its positive control still firing (2.5 FPFIX25-1).</summary>
/// <remarks>Run RED against the base engine and GREEN against the fixed one by setting DLTESTER_ENGINE_EXE.</remarks>

interface

implementation

uses
  DLT.V250fpfix251.Rules;

end.