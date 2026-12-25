unit DLT.Area.T2c1;  // dl:ok unit-used-by-no-unit@1e65 -- REVIEWED 2026-12-03 DTEST2c: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t2c1": DLTester twins of PowerShell runners (DTEST2c helper 1). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T2c1.ChartFileName,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-25 INT27: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c1.CommentCorpus,  // dl:ok unused-unit-in-uses@e53a -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c1.CommentFactsFixture,  // dl:ok unused-unit-in-uses@cb8e -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c1.CompareReal,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 COMPAREFIXTURE25: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c1.CompareRunFolder,  // dl:ok unused-unit-in-uses@5f22 -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c1.CompareVerb,  // dl:ok unused-unit-in-uses@2d8b -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c1.ComplianceLabelsGuard,  // dl:ok unused-unit-in-uses@712b -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c1.ComplianceProfile,  // dl:ok unused-unit-in-uses@ad21 -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c1.ConcatInLoopForIn,  // dl:ok unused-unit-in-uses@fc95 -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c1.ConcatInLoopNumeric,  // dl:ok unused-unit-in-uses@11e0 -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c1.ConcatInLoopPrecision,  // dl:ok unused-unit-in-uses@8622 -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c1.ConcatInLoopTypeAware,  // dl:ok unused-unit-in-uses@f537 -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c1.ConceptSearch,  // dl:ok unused-unit-in-uses@feed -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c1.ConfigDefaultsSourceNamed,  // dl:ok unused-unit-in-uses@55d3 -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c1.ConfigRuleKeyScope;  // dl:ok unused-unit-in-uses@69fd -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
