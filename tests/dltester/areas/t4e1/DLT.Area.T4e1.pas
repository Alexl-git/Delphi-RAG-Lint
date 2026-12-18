unit DLT.Area.T4e1;  // dl:ok unit-used-by-no-unit@3220 -- REVIEWED 2026-12-08 DTEST4E-LINT: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4e1": DLTester twins of compiler-blocked PowerShell runners (DTEST4E slice 1: build-and-run test exes). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>Every compile of these twins goes through DLT.T4e.Dcc (machine-wide gate, max 3 dcc). The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T4e1.MsBuildHygiene,
  DLT.T4e1.FieldrepoAlter,
  DLT.T4e1.FieldrepoBackup,
  DLT.T4e1.FieldrepoCsv,
  DLT.T4e1.FieldrepoFbimport,
  DLT.T4e1.FieldrepoLookupTier,
  DLT.T4e1.FieldrepoParamarray,
  DLT.T4e1.FieldrepoRegenPlan,
  DLT.T4e1.FieldrepoRegenProc,
  DLT.T4e1.FieldrepoRegenVerify,
  DLT.T4e1.FieldrepoSchema,
  DLT.T4e1.FieldrepoSchemafacts,
  DLT.T4e1.FieldrepoSeed,
  DLT.T4e1.FieldrepoSqlbackup,
  DLT.T4e1.FieldrepoTextbackup,
  DLT.T4e1.V151Wants,
  DLT.T4e1.V156Bkz,
  DLT.T4e1.V156Gcs,
  DLT.T4e1.V156Uip,
  DLT.T4e1.V160FrameGridmodel,
  DLT.T4e1.V160FrreadGridread,
  DLT.T4e1.V161Frame2Schema,
  DLT.T4e1.V162Gridprop,
  DLT.T4e1.V163RgModelFacts8,
  DLT.T4e1.V163RgModelSchema8,
  DLT.T4e1.V163RevmiscCyclefixSelf;

end.
