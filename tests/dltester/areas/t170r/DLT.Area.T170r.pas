unit DLT.Area.T170r;  // dl:ok unit-used-by-no-unit@e9d6 -- REVIEWED 2026-12-18 TESTCONVR: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t170r": DLTester twins of PowerShell runners of tests\autotest whose name starts with m-z, ranks 97-108 (TESTCONVR, 1.70). Twinned list: TWINNED.txt in this folder; label maps: PARITY.tsv and RED.tsv.</summary>
/// <remarks>Check-for-check twins: every assertion label of the runner (tests\dltester\parity\labels) is mapped by PARITY.tsv to a twin test and each twin has a RED row. A runner retired here may be mapped by an older area's PARITY.tsv (G51, TAILS_F, member_access_refs). No twin touches a real database; engine calls are spawned processes.</remarks>

interface

implementation

uses
  DLT.T170r.SqlJoin,  // dl:ok unused-unit-in-uses@bc36 -- REVIEWED 2026-12-18 TESTCONVR: linked for its initialization section, which registers the DUnitX fixture
  DLT.T170r.StrayLibraryRefusals,  // dl:ok unused-unit-in-uses@9123 -- REVIEWED 2026-12-18 TESTCONVR: linked for its initialization section, which registers the DUnitX fixture
  DLT.T170r.DataMod1,  // dl:ok unused-unit-in-uses@f1c8 -- REVIEWED 2026-12-18 TESTCONVR: linked for its initialization section, which registers the DUnitX fixture
  DLT.T170r.McpCheckInit;  // dl:ok unused-unit-in-uses@fd23 -- REVIEWED 2026-12-18 TESTCONVR: linked for its initialization section, which registers the DUnitX fixture

end.