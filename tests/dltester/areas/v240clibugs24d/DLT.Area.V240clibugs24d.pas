unit DLT.Area.V240clibugs24d;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 v240 CLIBUGS24-D: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v240clibugs24d": workspace status file counts and the one-column seed CSV.</summary>
/// <remarks>Owner: lane CLIBUGS24-D (2.4). Spawned engine; the Firebird check passes with SKIP on a machine without Firebird 4.</remarks>

interface

implementation

uses
  DLT.V240clibugs24d.Bugs;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 v240 CLIBUGS24-D: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
