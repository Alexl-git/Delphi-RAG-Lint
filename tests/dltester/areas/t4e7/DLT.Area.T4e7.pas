unit DLT.Area.T4e7;  // dl:ok unit-used-by-no-unit@8693 -- REVIEWED 2026-12-08 DTEST4E-LINT: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4e7": DLTester twins of compiler-blocked PowerShell runners (DTEST4E sub-slice t4e7: runners that compile a harness, fixture or generated unit themselves, FIXDCC, or run an engine verb that compiles, ENGDCC). Twinned list: TWINNED.txt in this folder; not twinned: skipped.lst.</summary>
/// <remarks>Every compile of these twins goes through DLT.T4e.Dcc (machine-wide gate, max 3 dcc) -- TT4eDcc.GatedRun or TT4e7.GatedBat / HarnessBuild -- writing into a TC4Fx scratch folder, never into the tree. The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T4e7.CyclefixR1Dcc,
  DLT.T4e7.CyclefixR1r2ComposeDcc,
  DLT.T4e7.CyclefixR2Dcc,
  DLT.T4e7.CyclefixR2InheritedDcc,
  DLT.T4e7.CyclefixR2MulticlassDcc,
  DLT.T4e7.CyclefixR2TypedeclDcc,
  DLT.T4e7.CyclefixRaisecastDcc,
  DLT.T4e7.CyclefixReindexFailScratch,
  DLT.T4e7.CyclefixShop,
  DLT.T4e7.CyclefixUntangleCatalog,
  DLT.T4e7.CyclefixWithself,
  DLT.T4e7.DbresolverProbe,
  DLT.T4e7.DiaglistHarness,
  DLT.T4e7.FreshFindings,
  DLT.T4e7.GateAdoption,
  DLT.T4e7.GenerateTestStubGuard,
  DLT.T4e7.GhostTextEndpointGuard,
  DLT.T4e7.HoverSignatureGuard,
  DLT.T4e7.IndexjobTests,
  DLT.T4e7.LintLineTooLong,
  DLT.T4e7.LintTreeCompileShadow,
  DLT.T4e7.LintfixCompilegate,
  DLT.T4e7.Members,
  DLT.T4e7.MenuTreeTests,
  DLT.T4e7.NamingFixGate,
  DLT.T4e7.NamingSynth,
  DLT.T4e7.ParserNorefs;

end.
