unit DLT.Area.V170tcaf;  // dl:ok unit-used-by-no-unit@f5f2 -- REVIEWED 2026-12-18 TESTCONVAF: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "V170tcaf": DLTester twins written by lane TESTCONVAF (1.70.1) for PowerShell runners that had none: cyclefix_b1_memberwrite_dcc, cyclefix_b4d_dcc. Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>Both twins compile with the dcc gate (DLT.T4e.Dcc) in a scratch folder and spawn the engine on scratch DBs; none touches a real DB.</remarks>

interface

implementation

uses
  DLT.V170tcaf.CyclefixB1MemberwriteDcc,
  DLT.V170tcaf.CyclefixB4dDcc;

end.