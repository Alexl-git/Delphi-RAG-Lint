unit DLT.Area.T4e9;  // dl:ok unit-used-by-no-unit@1539 -- REVIEWED 2026-12-08 DTEST4E-LINT: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t4e9": DLTester twins of compiler-blocked PowerShell runners (DTEST4E sub-slice t4e9: the v151 / v152 / v1523 fix-and-gate runners that compile a harness, a fixture or a generated unit themselves, FIXDCC, or run an engine verb that compiles, ENGDCC). Twinned list: TWINNED.txt in this folder; not twinned: skipped.lst.</summary>
/// <remarks>Every compile of these twins goes through DLT.T4e.Dcc (machine-wide gate, max 3 dcc) -- TT4eDcc.GatedRun or TT4e9.GatedBat / HarnessBuild -- writing into a TC4Fx scratch folder, never into the tree. The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T4e9.BkGate,
  DLT.T4e9.BkPerf,
  DLT.T4e9.BkScopeui,
  DLT.T4e9.CycFixHubsurface,
  DLT.T4e9.DfmrenFormRename,
  DLT.T4e9.Fincut,
  DLT.T4e9.Fixcompile,
  DLT.T4e9.Fixer2,
  DLT.T4e9.Fixer2b,
  DLT.T4e9.GateCompileGate,
  DLT.T4e9.HubDefault,
  DLT.T4e9.InitapiOrder,
  DLT.T4e9.PlugctxMenu,
  DLT.T4e9.Plugui,
  DLT.T4e9.RenameB23Gate,
  DLT.T4e9.Reparent,
  DLT.T4e9.Repprog,
  DLT.T4e9.Rtti2Generic,
  DLT.T4e9.StyFixes,
  DLT.T4e9.UsesRecoverGuard;

end.