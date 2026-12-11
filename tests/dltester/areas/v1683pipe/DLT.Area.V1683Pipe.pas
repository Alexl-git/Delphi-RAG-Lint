unit DLT.Area.V1683Pipe;  // dl:ok unit-used-by-no-unit@a001 -- REVIEWED 2026-12-10 v1683 PIPE: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v1683pipe": DLTester twins of PowerShell runners (1.68.3 lane PIPE, rows 2-11 of RELEASE-notwin.tsv). Evidence: C:\TEMP\claude\lanes\v1683\PIPE\EVIDENCE.tsv.</summary>
/// <remarks>The old runners stay until INT deletes them after AGREE. Every engine call of these twins is a spawned engine.</remarks>

interface

implementation

uses
  DLT.V1683Pipe.StageStall,  // dl:ok unused-unit-in-uses@a002 -- REVIEWED 2026-12-10 v1683 PIPE: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V1683Pipe.LhTypes;  // dl:ok unused-unit-in-uses@a003 -- REVIEWED 2026-12-10 v1683 PIPE: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
