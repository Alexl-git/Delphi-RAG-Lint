unit DLB.Discover;

/// <summary>What the battery runs: the run_*.ps1 runners under tests\ and the DLTester shards.</summary>
/// <remarks>The ORDER is that of PowerShell's Sort-Object, which compares with the ICU root collation (punctuation
/// before digits before letters, case ignored): DLBSortCompare reproduces it for ASCII paths.</remarks>

interface

uses
  System.Generics.Collections,
  DLB.Spawn;

type
  /// <summary>A PowerShell runner, the tester (before it is split into shards) or one tester shard.</summary>
  TDLBJobKind = (jkRunner, jkTester, jkShard);

  /// <summary>One unit of battery work and, after the run, its result.</summary>
  /// <remarks>Owned by the TObjectList it is enumerated into; Child is owned by the job.</remarks>
  TDLBJob = class
  public
    /// <summary>What the job is.</summary>
    Kind: TDLBJobKind;
    /// <summary>Runner: the .ps1 full path. Tester and shard: the tester exe.</summary>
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
    /// <summary>Shard: its passed, failed and skipped tests.</summary>
    TestPass, TestFail, TestSkip: Integer;  // dl:ok public-field@3a9e, grouped-declaration@3a9e -- REVIEWED 2026-12-24 PSINFRA26: plain data carrier of the test driver, no invariant to guard; REVIEWED 2026-12-24 SELFLZ26: the counters of one test result, always read together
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
    /// <summary>Everything the battery runs: the runners and the tester, sorted together.</summary>
    /// <param name="pRepo">Repo root.</param>
    /// <param name="pTester">Tester base name.</param>
    /// <returns>Repo-relative paths; the tester is in it when tests\dltester holds its .dpr.</returns>
    class function BatteryItems(const pRepo, pTester: string): TArray<string>;
    /// <summary>The battery item that stands for a tester.</summary>
    /// <param name="pTester">Tester base name.</param>
    /// <returns>e.g. tests/dltester/DLTester1.exe.</returns>
    class function TesterItem(const pTester: string): string;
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
    /// <summary>The least budget of a runner that is known to take longer than the default, 0 when none.</summary>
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

const
  /// <summary>The tester every verb uses when none is named.</summary>
  DLB_DEFAULT_TESTER = 'DLTester1';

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

class function TDLBDiscover.TesterItem(const pTester: string): string;
begin
  Result:= 'tests/dltester/' + pTester + '.exe';
end;

class function TDLBDiscover.BatteryItems(const pRepo, pTester: string): TArray<string>;  // dl:ok method-order@e0cb -- REVIEWED 2026-12-24 SELFLZ26: helper bodies stand before the first caller
begin
  Result:= nil;
  for var F: string in AllRunners(pRepo) do Result:= Result + [RelPath(pRepo, F)];
  if TFile.Exists(TPath.Combine(pRepo, 'tests\dltester\' + pTester + '.dpr')) then Result:= Result + [TesterItem(pTester)];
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
  PARADOX_SEC = 1800; { converts every sample table through the BDE host }
begin
  Result:= if SameText(pName, 'run_pipemod_paradox.ps1') then PARADOX_SEC else 0;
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
