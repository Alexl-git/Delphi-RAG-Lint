unit DLB.Discover;

/// <summary>What the battery runs: the run_*.ps1 runners under tests\ and the DLTester shards.</summary>
/// <remarks>DESIGN.txt sections 3 and 4. Mirrors tests\run_battery.ps1 (enumeration, default
/// exclusion, filters, dl:serial marker, Mandatory -Exe detection, budget floors) and
/// tests\dltester\run_dltester.ps1 (category census, shard plan) line for line, including the
/// ORDER: PowerShell's Sort-Object compares with the ICU root collation (punctuation before digits
/// before letters, case ignored), which DLBSortCompare reproduces for ASCII paths.</remarks>

interface

uses
  System.Generics.Collections,
  DLB.Spawn;

type
  /// <summary>A job is a PowerShell runner or a native DLTester shard.</summary>
  TDLBJobKind = (jkRunner, jkShard);

  /// <summary>One unit of battery work and, after the run, its result.</summary>
  /// <remarks>Owned by the TObjectList it is enumerated into; Child is owned by the job.</remarks>
  TDLBJob = class
  public
    /// <summary>Runner or shard.</summary>
    Kind: TDLBJobKind;
    /// <summary>Runner: the .ps1 full path. Shard: the tester exe.</summary>
    FullPath: string;
    /// <summary>The results.csv Runner column (repo-relative, forward slashes).</summary>
    Rel: string;
    /// <summary>File name (the budget-table key).</summary>
    Name: string;
    /// <summary>dl:serial reason ('' = may run concurrently).</summary>
    SerialWhy: string;
    /// <summary>The runner declares [Parameter(Mandatory)][string]$Exe.</summary>
    NeedsExe: Boolean;
    /// <summary>Wall-clock budget in seconds (set by the battery).</summary>
    Budget: Integer;
    /// <summary>Shard: the DUnitX filter arguments.</summary>
    ShardArgs: TArray<string>;
    /// <summary>Shard: the category name ('uncategorised' for the catch-all).</summary>
    ShardName: string;
    /// <summary>Shard: its NUnit XML.</summary>
    XmlPath: string;
    /// <summary>Shard: its working folder.</summary>
    WorkDir: string;
    /// <summary>Shard: passed / failed test cases read from the XML.</summary>
    ShardPass, ShardFail: Integer;
    /// <summary>The running child (nil before start and after reaping).</summary>
    Child: TDLBChild;
    /// <summary>PASS / SKIP / FAIL / TIMEOUT; '' = no result.</summary>
    State: string;
    /// <summary>Exit code text; '' when killed (the CSV writes an empty field, like $null).</summary>
    ExitCode: string;
    /// <summary>Elapsed seconds.</summary>
    Seconds: Double;
    /// <summary>stdout log path (stderr = LogFile + '.err').</summary>
    LogFile: string;
    /// <summary>Processes the job still held when the runner exited (killed at job close).</summary>
    Leftovers: Integer;
    /// <summary>Frees the child.</summary>
    destructor Destroy; override;
  end;

  /// <summary>Enumeration and selection of the battery set.</summary>
  TDLBDiscover = class
  public
    /// <summary>Every tests\**\run_*.ps1, sorted like Sort-Object FullName.</summary>
    /// <param name="pRepo">Repo root.</param>
    /// <returns>Full paths.</returns>
    class function AllRunners(const pRepo: string): TArray<string>;
    /// <summary>Repo-relative path with forward slashes.</summary>
    /// <param name="pRepo">Repo root (no trailing backslash).</param>
    /// <param name="pFull">A path under it.</param>
    /// <returns>e.g. tests/autodoc/run_doc_cap.ps1.</returns>
    class function RelPath(const pRepo, pFull: string): string;
    /// <summary>The dl:serial reason in the first 60 lines (line-anchored), '' when none.</summary>
    /// <param name="pPath">Runner path.</param>
    /// <returns>The reason text.</returns>
    class function SerialReason(const pPath: string): string;
    /// <summary>True when the runner declares a mandatory -Exe parameter (the driver then passes the tree's engine).</summary>
    /// <param name="pPath">Runner path.</param>
    /// <returns>Whether -Exe must be passed.</returns>
    class function NeedsExe(const pPath: string): Boolean;
    /// <summary>The budget floor of a runner (run_battery.ps1 $RunnerBudgetSec), 0 when none.</summary>
    /// <param name="pName">Runner file name.</param>
    /// <returns>Seconds.</returns>
    class function BudgetFloor(const pName: string): Integer;
    /// <summary>The suite bucket of a relative path: its second segment, or '(tests root)'.</summary>
    /// <param name="pRel">Relative path.</param>
    /// <returns>Suite name.</returns>
    class function SuiteOf(const pRel: string): string;
    /// <summary>DUnitX categories under tests\dltester\areas, ordered by attribute count desc, then name.</summary>
    /// <param name="pAreasDir">The areas folder.</param>
    /// <returns>Category names.</returns>
    class function Categories(const pAreasDir: string): TArray<string>;
  end;

/// <summary>Compares two strings the way PowerShell 7 Sort-Object does for ASCII text (ICU root
/// collation at primary strength: whitespace, punctuation in ICU order, digits, letters; case ignored).</summary>
/// <param name="pA">Left.</param>
/// <param name="pB">Right.</param>
/// <returns>Negative, 0 or positive.</returns>
function DLBSortCompare(const pA, pB: string): Integer;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Defaults;

const
  { ICU root primary order of printable ASCII, measured with pwsh 7 Sort-Object (en-US). }
  ICU_ORDER = '_-,;:!?.''"()[]{}@*/\&#%`^+<=>|~$0123456789abcdefghijklmnopqrstuvwxyz';
  SERIAL_SCAN_LINES = 60;
  WEIGHT_WHITESPACE = 1;
  WEIGHT_BASE = 10;
  WEIGHT_OTHER = 1000;

var
  GWeights: array[0..127] of Integer;

procedure InitWeights;
begin
  for var I: Integer:= 0 to High(GWeights) do GWeights[I]:= WEIGHT_OTHER + I;
  for var C: Char in [#9, #10, #11, #12, #13, ' '] do GWeights[Ord(C)]:= WEIGHT_WHITESPACE;
  for var I: Integer:= 1 to Length(ICU_ORDER) do
  begin
    GWeights[Ord(ICU_ORDER[I])]:= WEIGHT_BASE + I;
    if CharInSet(ICU_ORDER[I], ['a'..'z']) then GWeights[Ord(UpCase(ICU_ORDER[I]))]:= WEIGHT_BASE + I;
  end;
end;

function Weight(pC: Char): Integer;
begin
  if Ord(pC) <= High(GWeights) then Result:= GWeights[Ord(pC)]
  else Result:= WEIGHT_OTHER + Ord(pC);
end;

function DLBSortCompare(const pA, pB: string): Integer;
begin
  var N: Integer:= Length(pA);
  if Length(pB) < N then N:= Length(pB);
  for var I: Integer:= 1 to N do
  begin
    Result:= Weight(pA[I]) - Weight(pB[I]);
    if Result <> 0 then Exit;
  end;
  Result:= Length(pA) - Length(pB);
end;

{ TDLBJob }

destructor TDLBJob.Destroy;
begin
  Child.Free;
  inherited;
end;

{ TDLBDiscover }

class function TDLBDiscover.AllRunners(const pRepo: string): TArray<string>;
begin
  Result:= TDirectory.GetFiles(TPath.Combine(pRepo, 'tests'), 'run_*.ps1', TSearchOption.soAllDirectories);
  TArray.Sort<string>(Result, TComparer<string>.Construct(DLBSortCompare));
end;

class function TDLBDiscover.RelPath(const pRepo, pFull: string): string;
begin
  Result:= pFull.Substring(Length(ExcludeTrailingPathDelimiter(pRepo)) + 1).Replace('\', '/');
end;

class function TDLBDiscover.SerialReason(const pPath: string): string;
begin
  Result:= '';
  var R: TStreamReader:= TStreamReader.Create(pPath, TEncoding.UTF8, True);
  try
    var N: Integer:= 0;
    while (not R.EndOfStream) and (N < SERIAL_SCAN_LINES) do
    begin
      var M: TMatch:= TRegEx.Match(R.ReadLine, '^\s*#\s*dl:serial:\s*(.+?)\s*$');
      Inc(N);
      if M.Success then Exit(M.Groups[1].Value);
    end;
  finally
    R.Free;
  end;
end;

class function TDLBDiscover.NeedsExe(const pPath: string): Boolean;
begin
  Result:= TRegEx.IsMatch(TFile.ReadAllText(pPath), '\[Parameter\(Mandatory\)\]\[string\]\$Exe\b', [roIgnoreCase]);
end;

class function TDLBDiscover.BudgetFloor(const pName: string): Integer;
const
  { run_battery.ps1 $RunnerBudgetSec, verbatim (the reasons are in that file). }
  NAMES: array[0..5] of string = ('run_doctests_v021.ps1', 'run_lint_tests.ps1', 'run_fix_fixtures.ps1',
    'run_docregions_equivalence.ps1', 'run_featuregen_tests.ps1', 'run_dltester.ps1');
  SECS: array[0..5] of Integer = (3000, 2100, 1200, 2400, 1500, 2400);
begin
  for var I: Integer:= Low(NAMES) to High(NAMES) do
    if SameText(NAMES[I], pName) then Exit(SECS[I]);
  Result:= 0;
end;

class function TDLBDiscover.SuiteOf(const pRel: string): string;
begin
  var Parts: TArray<string>:= pRel.Split(['/']);
  if Length(Parts) > 2 then Result:= Parts[1] else Result:= '(tests root)';
end;

class function TDLBDiscover.Categories(const pAreasDir: string): TArray<string>;
begin
  var Counts: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create(TIStringComparer.Ordinal);
  try
    if TDirectory.Exists(pAreasDir) then
      for var F: string in TDirectory.GetFiles(pAreasDir, '*.pas', TSearchOption.soAllDirectories) do
        for var Line: string in TFile.ReadAllLines(F) do
        begin
          var T: string:= Line.Trim;
          if T.StartsWith('//') or T.StartsWith('{') or T.StartsWith('(*') then Continue;
          for var M: TMatch in TRegEx.Matches(T, '\[\s*Category\s*\(\s*''([^'']+)''\s*\)\s*\]') do
            for var Piece: string in M.Groups[1].Value.Split([',', ';']) do
            begin
              var C: string:= Piece.Trim;
              if C = '' then Continue;
              var Old: Integer;
              if not Counts.TryGetValue(C, Old) then Old:= 0;
              Counts.AddOrSetValue(C, Old + 1);
            end;
        end;
    Result:= Counts.Keys.ToArray;
    TArray.Sort<string>(Result, TComparer<string>.Construct(
      function(const pA, pB: string): Integer
      begin
        Result:= Counts[pB] - Counts[pA];
        if Result = 0 then Result:= DLBSortCompare(pA, pB);
      end));
  finally
    Counts.Free;
  end;
end;

initialization
  InitWeights;

end.
