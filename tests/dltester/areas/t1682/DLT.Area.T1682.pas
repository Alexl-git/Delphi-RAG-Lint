unit DLT.Area.T1682;  // dl:ok unit-used-by-no-unit@1682 -- REVIEWED 2026-12-10 TESTS1682: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t1682": DLTester guards added by the 1.68.2 TESTS lane (no PowerShell twin: new tests are Delphi only).</summary>
/// <remarks>Category t1682. Engine calls are spawned; no test touches a real DB.</remarks>

interface

implementation

uses
  DLT.T1682.BoundedWaits,
  DLT.T1682.EnvHelpTable,
  DLT.T1682.EnvHelpTableRunner,
  DLT.T1682.InsertAfterUses;

end.
