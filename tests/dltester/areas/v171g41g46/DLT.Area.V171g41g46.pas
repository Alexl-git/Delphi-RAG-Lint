unit DLT.Area.V171g41g46;  // dl:ok unit-used-by-no-unit@a248 -- REVIEWED 2026-12-18 G41G46: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v171g41g46": DLTester twin of tests\autotest\run_v156_G46.ps1 (lane G41G46, 1.71). run_v156_G41.ps1 was already twinned and retired in t170n (TESTCONVN). Twinned list: TWINNED.txt in this folder; label maps: PARITY.tsv and RED.tsv.</summary>
/// <remarks>Check-for-check twin: every assertion label of the runner (tests\dltester\parity\labels) is mapped by PARITY.tsv to a twin test and each twin has a RED row. The twin builds scratch git and hg repositories in its own scratch folder and drops them; no real database is touched.</remarks>

interface

implementation

uses
  DLT.V171g41g46.G46;

end.
