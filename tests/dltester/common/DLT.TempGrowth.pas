unit DLT.TempGrowth;

/// <summary>The battery's temp-growth net (v1511 HYG H01): the engine-copying tests must not leave work folders behind. A snapshot of the watched folders at the start of a battery, compared at its end.</summary>
/// <remarks>Used by DLBattery.exe (DLB.Battery) and pinned by the twin DLT.T4cs1.BatteryTempGrowthGuard. tests\run_battery.ps1 holds the same rule between its "growth-net" markers until it is retired; the twin compares the two. Not thread-safe.</remarks>

interface

type
  /// <summary>One snapshot of the watched work folders and the comparison against it.</summary>
  /// <remarks>Watched: the direct sub folders of the roots named drag-lint-*, draglint_*, draglint-*, drag_lint_*, reparse_guard_* or dl-* (any case). Not watched, because each is one bounded cache or one fixed folder whatever the number of runs: drag-lint-hermetic*, drag-lint-cache*, and exactly draglint_firedacload, draglint_glyphdecode, draglint_checkunit, draglint_fixture_dcu (draglint_checkunit_x still counts). Another session that writes to a root during the run counts as growth; the report names the folders so it can be judged.</remarks>
  TDLTempGrowth = class
  strict private
    FRoots: TArray<string>;
    FBefore: TArray<string>;
  public
    /// <summary>Takes the snapshot.</summary>
    /// <param name="pRoots">Folders whose direct sub folders are watched; a missing one is skipped.</param>
    constructor Create(const pRoots: TArray<string>);
    /// <summary>The watched folders that exist now and were not in the snapshot.</summary>
    /// <returns>Full paths; empty = no growth.</returns>
    function NewDirs: TArray<string>;
    /// <summary>The report of a comparison.</summary>
    /// <param name="pNew">What NewDirs returned.</param>
    /// <returns>One TEMP GROWTH GUARD: PASS line, or a FAIL line followed by one line per folder.</returns>
    class function Report(const pNew: TArray<string>): string;
    /// <summary>The roots of a battery: C:\TEMP and the TEMP folder of this process.</summary>
    /// <returns>The folders without a trailing backslash; one entry when they are the same.</returns>
    class function DefaultRoots: TArray<string>;
    /// <summary>The watched folders below pRoots right now.</summary>
    /// <param name="pRoots">The roots; a missing one is skipped.</param>
    /// <returns>Full paths.</returns>
    class function Watched(const pRoots: TArray<string>): TArray<string>;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils;

const
  SHARED_ROOT = 'C:\TEMP';  // dl:ok hardcoded-absolute-path@e8bf -- REVIEWED 2026-12-24 PS26-04B: the shared work folder of the test machines, watched on purpose; a missing root is skipped; dl-hyg:ok a root this unit only lists, it writes nothing there
  WATCHED_PREFIXES: array[0..5] of string = ('drag-lint-', 'draglint_', 'draglint-', 'drag_lint_', 'reparse_guard_', 'dl-');
  CACHE_PREFIXES: array[0..1] of string = ('drag-lint-hermetic', 'drag-lint-cache');
  FIXED_NAMES: array[0..3] of string = ('draglint_firedacload', 'draglint_glyphdecode', 'draglint_checkunit', 'draglint_fixture_dcu');

/// <summary>True when a folder name is one the net watches.</summary>
function IsWatched(const pName: string): Boolean;
begin
  Result:= False;
  if MatchText(pName, FIXED_NAMES) then
    Exit;
  for var C: string in CACHE_PREFIXES do
    if StartsText(C, pName) then
      Exit;
  for var P: string in WATCHED_PREFIXES do
    if StartsText(P, pName) then
      Exit(True);
end;

constructor TDLTempGrowth.Create(const pRoots: TArray<string>);
begin
  inherited Create;
  FRoots:= pRoots;
  FBefore:= Watched(FRoots);
end;

function TDLTempGrowth.NewDirs: TArray<string>;
begin
  Result:= nil;
  for var D: string in Watched(FRoots) do
    if not MatchText(D, FBefore) then
      Result:= Result + [D];
end;

class function TDLTempGrowth.Report(const pNew: TArray<string>): string;
begin
  if Length(pNew) = 0 then
    Exit('TEMP GROWTH GUARD: PASS (no new work dirs)');
  Result:= Format('TEMP GROWTH GUARD: FAIL -- %d new work dir(s) left behind:', [Length(pNew)]) + sLineBreak + '  ' + string.Join(sLineBreak + '  ', pNew);
end;

class function TDLTempGrowth.DefaultRoots: TArray<string>;
begin
  Result:= [SHARED_ROOT];
  var Own: string:= ExcludeTrailingPathDelimiter(TPath.GetTempPath);  // dl-hyg:ok a root this unit only lists, it writes nothing there
  if not SameText(Own, SHARED_ROOT) then
    Result:= Result + [Own];
end;

class function TDLTempGrowth.Watched(const pRoots: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var R: string in pRoots do
    if TDirectory.Exists(R) then
      for var D: string in TDirectory.GetDirectories(R) do
        if IsWatched(ExtractFileName(D)) then
          Result:= Result + [D];
end;

end.
