unit DLT.Area.T210c4;  // dl:ok unit-used-by-no-unit@t210 -- REVIEWED 2026-12-20 CONV4: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t210c4": DLTester twins of PowerShell runners (conversion lane CONV4, 2.1) and the parity evidence of the runners it retired. Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The parity rows (PARITY.tsv, RED.tsv) also cover twins that live in older areas (t2a2, t2c4, t4e1, t4e2, t4fs1).</remarks>

interface

implementation

uses
  DLT.T210c4.CsvDriverTests,  // dl:ok unused-unit-in-uses@t210 -- REVIEWED 2026-12-20 CONV4: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T210c4.NodbErrorOnStderr;  // dl:ok unused-unit-in-uses@t210 -- REVIEWED 2026-12-20 CONV4: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
