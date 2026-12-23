unit DLT.Area.T4e2;  // dl:ok unit-used-by-no-unit@41e1 -- REVIEWED 2026-12-08 DTEST4E-LINT: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4e2": DLTester twins of compiler-blocked PowerShell runners (DTEST4E slice 2: build-and-run test exes with engine / CLI / form extras). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>Every compile of these twins goes through DLT.T4e.Dcc (machine-wide gate, max 3 dcc). The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T4e2.FeaturegenTests,
  DLT.T4e2.FieldrepoEditor,
  DLT.T4e2.FieldrepoFbconn,
  DLT.T4e2.FieldrepoLookupLayer,
  DLT.T4e2.FieldrepoLookupLocal,
  DLT.T4e2.FieldrepoLookupSource,
  DLT.T4e2.FieldrepoModel,
  DLT.T4e2.V156Ancdfm,
  DLT.T4e2.V156Gcpm,
  DLT.T4e2.V156Lin1,
  DLT.T4e2.V156Uim,
  DLT.T4e2.V164Fdgpevents,
  DLT.T4e2.V165R3bRepoext2,
  DLT.T4e2.V165RgB,
  DLT.T4e2.V166R5VariantPunning;

end.