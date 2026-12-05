unit DLT.Area.T2d1;  // dl:ok unit-used-by-no-unit@7d7d -- REVIEWED 2026-12-04 DLINT: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t2d1": DLTester twins of PowerShell runners (DTEST2d, convert_* / cycle_* / cyclefix_*). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T2d1.ConvertDefaultsFileScope,  // dl:ok unused-unit-in-uses@7a58 -- REVIEWED 2026-12-03 DTEST2d: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2d1.ConvertGlyphExpr,  // dl:ok unused-unit-in-uses@9254 -- REVIEWED 2026-12-03 DTEST2d: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2d1.ConvertScaffold,  // dl:ok unused-unit-in-uses@efba -- REVIEWED 2026-12-03 DTEST2d: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2d1.ConvertSinglePass,  // dl:ok unused-unit-in-uses@7d98 -- REVIEWED 2026-12-03 DTEST2d: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2d1.ConvertTagDirective,  // dl:ok unused-unit-in-uses@9cf5 -- REVIEWED 2026-12-03 DTEST2d: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2d1.ConvertValidateRawArrow,  // dl:ok unused-unit-in-uses@e75d -- REVIEWED 2026-12-03 DTEST2d: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2d1.CycleParticipantUnit,  // dl:ok unused-unit-in-uses@2949 -- REVIEWED 2026-12-03 DTEST2d: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2d1.CyclefixC3FalsePositives,  // dl:ok unused-unit-in-uses@1f4a -- REVIEWED 2026-12-03 DTEST2d: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2d1.CyclefixDotted,  // dl:ok unused-unit-in-uses@89fc -- REVIEWED 2026-12-03 DTEST2d: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2d1.CyclefixEdgeSurface,  // dl:ok unused-unit-in-uses@20da -- REVIEWED 2026-12-03 DTEST2d: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2d1.CyclefixIncludeRefuse;  // dl:ok unused-unit-in-uses@85a1 -- REVIEWED 2026-12-03 DTEST2d: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.