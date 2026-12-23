unit DLT.Area.V250fpfix255;  // dl:ok unit-used-by-no-unit@c202 -- REVIEWED 2026-12-23 FPFIX25-5: area manifest by design: the tester dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v250fpfix255": the security-rule false positives of 2.5 FPFIX25-5 (loopback / version strings, trusted-login empty password, test-unit seeds / connection strings / pipes, named constants in SQL, KEY_ constants, extension LIKE filters, NULL DACL of an anonymous pipe).</summary>
/// <remarks>Run RED against the base engine and GREEN against the fixed one by setting DLTESTER_ENGINE_EXE.</remarks>

interface

implementation

uses
  DLT.V250fpfix255.Rules;

end.
