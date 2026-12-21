unit DRagLint.Charts.TestShow;

{ drag-lint 2.1 -- lane N21: where imported coverage and test results show up (spec 2026-12-20-coverage-test-results-import-design.md,
  section 6): ask risk, ask tested-by and the context line.
  Two rules, both from the spec: a number without its date is not shown, and a missing import shows nothing, not 0 %.
  The date of coverage is the time of its sidecar (<db>.coverage.json; the report file's own time is not stored); the date
  of test results is the `imported` stamp of <db>.tests.json. Everything here is read-only. }

interface

/// <summary>The date part of a stored stamp.</summary>
/// <param name="pStamp">`yyyy-mm-dd` or `yyyy-mm-ddThh:nn:ss`.</param>
/// <returns>`yyyy-mm-dd`; empty when the stamp does not start with a date.</returns>
function ShowDate(const pStamp: string): string;  // dl:ok unused-public-symbol@32fe -- REVIEWED 2026-12-21 v210 INTLINT: public so the DLTester area DLT.V210testshow.Show can call it; the index covers drag-lint.dproj only, not the test project

/// <summary>The coverage of one routine or index, with its date.</summary>
/// <param name="pCovered">Lines that ran.</param>
/// <param name="pTotal">Lines counted.</param>
/// <param name="pDate">When the coverage was imported, `yyyy-mm-dd`.</param>
/// <returns>`coverage 62 % (2026-12-19)`; empty when there is no date or no counted line (a number without its date is not shown; no data is not 0 %).</returns>
function CoverageText(pCovered, pTotal: Integer; const pDate: string): string;  // dl:ok unused-public-symbol@d25e -- REVIEWED 2026-12-21 v210 INTLINT: public so the DLTester area DLT.V210testshow.Show can call it; the index covers drag-lint.dproj only, not the test project

/// <summary>The totals of the last test import, with its date.</summary>
/// <param name="pPassed">Results that passed.</param>
/// <param name="pFailed">Results that failed or errored.</param>
/// <param name="pTotal">Results in the import.</param>
/// <param name="pDate">When the import ran, `yyyy-mm-dd`.</param>
/// <returns>`last test result 118 passed, 2 failed (2026-12-19)`; empty when there is no date or no result.</returns>
function TestResultText(pPassed, pFailed, pTotal: Integer; const pDate: string): string;  // dl:ok unused-public-symbol@cb49 -- REVIEWED 2026-12-21 v210 INTLINT: public so the DLTester area DLT.V210testshow.Show can call it; the index covers drag-lint.dproj only, not the test project

/// <summary>The note on a test node of ask tested-by.</summary>
/// <param name="pOutcome">`passed`, `failed`, `error` or `ignored`; empty when the test has no row in the import.</param>
/// <param name="pDate">When the import ran, `yyyy-mm-dd`.</param>
/// <returns>`failed 2026-12-19`; empty without a result or without a date (the node stays grey).</returns>
function OutcomeNote(const pOutcome, pDate: string): string;

/// <summary>The date of the coverage imported for an index.</summary>
/// <param name="pDbPath">The index file.</param>
/// <returns>`yyyy-mm-dd` of the sidecar file; empty when there is no sidecar.</returns>
function CoverageSidecarDate(const pDbPath: string): string;

/// <summary>The test totals of an index, ready to print.</summary>
/// <param name="pDbPath">The index file.</param>
/// <returns>TestResultText of the last import; empty when none was made.</returns>
function LastTestResultText(const pDbPath: string): string;

/// <summary>The line `context` adds under a routine: its coverage and the last test result.</summary>
/// <param name="pDbPath">The index file (the one that holds the sidecars).</param>
/// <param name="pQName">The qualified name the bundle resolved, `Unit.Class.Method`.</param>
/// <returns>`coverage 62 % (2026-12-19), last test result 3 passed, 1 failed (2026-12-19)`, or only the part that exists; empty when neither does.</returns>
function ContextTestLine(const pDbPath, pQName: string): string;

implementation

uses
  System.SysUtils, System.IOUtils,
  DRagLint.CLI.Coverage, DRagLint.CLI.Tests;

const
  DATE_LENGTH = 10;
  DATE_DASH_1 = 5;
  DATE_DASH_2 = 8;
  PERCENT_FULL = 100;

function ShowDate(const pStamp: string): string;
begin
  Result:= '';
  if (Length(pStamp) < DATE_LENGTH) or (pStamp[DATE_DASH_1] <> '-') or (pStamp[DATE_DASH_2] <> '-') then
    Exit;
  var Day:= Copy(pStamp, 1, DATE_LENGTH);
  for var I:= 1 to DATE_LENGTH do
    if (I <> DATE_DASH_1) and (I <> DATE_DASH_2) and not CharInSet(Day[I], ['0'..'9']) then
      Exit;
  Result:= Day;
end;

function CoverageText(pCovered, pTotal: Integer; const pDate: string): string;
begin
  Result:= '';
  if (pTotal <= 0) or (ShowDate(pDate) = '') then
    Exit;
  Result:= Format('coverage %d %% (%s)', [(pCovered * PERCENT_FULL + pTotal div 2) div pTotal, ShowDate(pDate)]);
end;

function TestResultText(pPassed, pFailed, pTotal: Integer; const pDate: string): string;
begin
  Result:= '';
  if (pTotal <= 0) or (ShowDate(pDate) = '') then
    Exit;
  Result:= Format('last test result %d passed, %d failed (%s)', [pPassed, pFailed, ShowDate(pDate)]);
end;

function OutcomeNote(const pOutcome, pDate: string): string;
begin
  Result:= '';
  if (pOutcome = '') or (ShowDate(pDate) = '') then
    Exit;
  Result:= pOutcome + ' ' + ShowDate(pDate);
end;

function CoverageSidecarDate(const pDbPath: string): string;
begin
  Result:= '';
  var Path:= CoverageSidecarPath(pDbPath);
  if TFile.Exists(Path) then
    Result:= FormatDateTime('yyyy"-"mm"-"dd', TFile.GetLastWriteTime(Path));
end;

function LastTestResultText(const pDbPath: string): string;
begin
  Result:= '';
  var Sum: TTestsSummary;
  if LoadTestsSummary(pDbPath, Sum) then
    Result:= TestResultText(Sum.Passed, Sum.Failed, Sum.Total, Sum.Imported);
end;

{ The coverage record of the routine a qualified name names: the file's unit name prefixes the name, the record's
  Class.Method (or routine) name ends it. The longest record name wins. }
function RoutineCoverageText(const pDbPath, pQName: string): string;
begin
  Result:= '';
  var Cov: TCoverageData;
  if not LoadCoverageSidecar(pDbPath, Cov) then
    Exit;
  var Best:= -1;
  var BestLen:= 0;
  for var K:= 0 to High(Cov.Routines) do
  begin
    var R:= Cov.Routines[K];
    var UnitPart:= ChangeFileExt(ExtractFileName(R.FileName.Replace('/', '\')), '');
    if (R.Name <> '') and (R.Name.Length > BestLen) and pQName.StartsWith(UnitPart + '.', True)
      and (SameText(pQName, UnitPart + '.' + R.Name) or pQName.EndsWith('.' + R.Name, True)) then
    begin
      Best:= K;
      BestLen:= R.Name.Length;
    end;
  end;
  if Best >= 0 then
    Result:= CoverageText(Cov.Routines[Best].Covered, Cov.Routines[Best].Total, CoverageSidecarDate(pDbPath));
end;

function ContextTestLine(const pDbPath, pQName: string): string;
begin
  Result:= RoutineCoverageText(pDbPath, pQName);
  var Tests:= LastTestResultText(pDbPath);
  if Result = '' then
    Result:= Tests
  else if Tests <> '' then
    Result:= Result + ', ' + Tests;
end;

end.