unit DLT.Area.T170w;

/// <summary>Area manifest "t170w": DLTester twins of PowerShell runners of tests\autotest whose name starts with m-z, ranks 133-144 by battery duration (TESTCONVW, 1.70). Twinned list: TWINNED.txt in this folder; label maps: PARITY.tsv and RED.tsv.</summary>
/// <remarks>Check-for-check twins: every assertion label of the runner (tests\dltester\parity\labels) is mapped by PARITY.tsv to a twin test and each twin has a RED row. No twin touches a real database; engine calls are spawned processes.</remarks>

interface

implementation

uses
  DLT.T170w.OutputLocations,
  DLT.T170w.OutlineImplLines,
  DLT.T170w.McpContextCap,
  DLT.T170w.McpExceptionFactsGuard;

end.
