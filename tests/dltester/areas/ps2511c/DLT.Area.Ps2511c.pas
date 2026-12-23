unit DLT.Area.Ps2511c;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 PS25-11C: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "ps2511c" (2.5, lane PS25-11C): DLTester twins of run_unwith.ps1 and run_multi_project_rename.ps1, check for check. Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>Every engine call is a spawned engine copy on scratch fixture DBs or a scratch copy of the platform library; every compiler run holds a TT4eDcc slot. No twin opens a real DB.</remarks>

interface

implementation

uses
  DLT.Ps2511c.Unwith,
  DLT.Ps2511c.MultiProjectRename;

end.
