unit DLT.Area.T170at;  // dl:ok unit-used-by-no-unit@599b -- REVIEWED 2026-12-18 TESTCONVAT: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t170at": DLTester twin of a PowerShell runner of tests\autotest (TESTCONVAT, chunk 026, 1.70): run_fieldrepo_ormgen_run. Twinned list: TWINNED.txt in this folder; label map: PARITY.tsv and RED.tsv.</summary>
/// <remarks>Check-for-check twin: every assertion label of the runner (tests\dltester\parity\labels) is mapped by PARITY.tsv to a twin test and each twin has a RED row. Every compile goes through DLT.T4e.Dcc; engine calls are spawned processes.</remarks>

interface

implementation

uses
  DLT.T170at.FieldrepoOrmgenRun;

end.