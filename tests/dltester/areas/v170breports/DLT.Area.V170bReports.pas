unit DLT.Area.V170bReports;  // dl:ok unit-used-by-no-unit@398f -- REVIEWED 2026-12-18 v170b REPORTS: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v170breports": 1.70 lane REPORTS -- compile-check counts one error once (COMPILE-COUNT)
/// and `query hints` lists it once however often it was compiled (row (c)); lane HINTS: compile-check replaces the units' stored rows, import-log is idempotent. Row (e) lives in v169chartreport.</summary>

interface

implementation

uses
  DLT.V170bReports.CompileCount,
  DLT.V170bReports.HintsReplace;

end.
