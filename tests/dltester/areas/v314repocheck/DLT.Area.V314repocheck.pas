unit DLT.Area.V314repocheck;

/// <summary>Area manifest "v314repocheck": repo check-all, repo compare-db and the rows alter-table names (2.14).</summary>
/// <remarks>New tests, not twins of a PowerShell runner. Every database is made by the test in a private embedded Firebird 4.</remarks>

interface

implementation

uses
  DLT.V314repocheck.BreakingRows,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-30 REPOCHECK314: as below
  DLT.V314repocheck.CompareDb,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-30 REPOCHECK314: as below
  DLT.V314repocheck.CheckAll;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-30 REPOCHECK314: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
