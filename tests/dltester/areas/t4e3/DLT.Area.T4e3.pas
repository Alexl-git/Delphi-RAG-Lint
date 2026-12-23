unit DLT.Area.T4e3;  // dl:ok unit-used-by-no-unit@35f1 -- REVIEWED 2026-12-08 DTEST4E-LINT: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4e3": DLTester twins of compiler-blocked PowerShell runners (DTEST4E slice 3: large build-and-run exe runners with engine / CLI / form extras). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>Every compile of these twins goes through DLT.T4e.Dcc (machine-wide gate, max 3 dcc). The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T4e3.Calcgen,
  DLT.T4e3.Constgen,
  DLT.T4e3.FieldrepoDfmread,
  DLT.T4e3.FieldrepoDfmwrite,
  DLT.T4e3.FieldrepoHandlers,
  DLT.T4e3.FieldrepoLookupOrm3Cache,
  DLT.T4e3.FieldrepoLookupOrm3Compile,
  DLT.T4e3.FieldrepoOrmgenGolden,
  DLT.T4e3.FieldrepoParamarrayGolden,
  DLT.T4e3.PipemodCore,
  DLT.T4e3.V155Xtable,
  DLT.T4e3.V156Gcpp,
  DLT.T4e3.V156Gcr2,
  DLT.T4e3.V156Gcw,
  DLT.T4e3.V160Frwrite,
  DLT.T4e3.V161Fr2events,
  DLT.T4e3.V163Fr3write,
  DLT.T4e3.V163X6Readers,
  DLT.T4e3.V166Ormt2D,
  DLT.T4e3.V166RgCLegacy;

end.