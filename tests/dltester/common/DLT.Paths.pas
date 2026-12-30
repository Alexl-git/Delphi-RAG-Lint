unit DLT.Paths;

/// <summary>Where the DLTester harness finds the repository, its fixtures and the
/// engine home it runs in.</summary>
/// <remarks>The tester exe IS the engine home for white-box runs: the engine resolves
/// rules\, casts.castlib and its DLLs from ParamStr(0)'s folder, so
/// DLBattery.exe build stages those companions beside DLTesterN.exe. No drag-lint.json
/// is staged there (hermetic: the machine manifest never reaches a test).</remarks>

interface

uses
  System.SysUtils;

type
  /// <summary>Static path helpers; no state besides a cached repository root.</summary>
  TDLPaths = class
  public
    /// <summary>The repository root (the folder holding rules\ and src\cli\).</summary>
    /// <returns>Absolute path without a trailing delimiter.</returns>
    /// <exception cref="EDLPathError">Raised when DLTESTER_REPO names a folder without rules\ or src\cli\drag-lint.dpr (the
    /// tree above the exe must never stand in for it), or when it is not set and no parent of the exe has both.</exception>
    /// <remarks>DLTESTER_REPO overrides the walk up from the exe folder. The variable is checked when the program starts: exit code 3.</remarks>
    class function RepoRoot: string;
    /// <summary>A path below the repository root.</summary>
    /// <param name="pRelative">Relative path, backslash-separated (e.g. 'tests\autodoc\fixtures\cap').</param>
    /// <returns>The absolute path; existence is not checked.</returns>
    class function Repo(const pRelative: string): string;
    /// <summary>The source of the command line, for a check that reads it as text.</summary>
    /// <returns>DRagLint.CLI.Support, QueryVerbs, IndexRun, LintRun, UsesVerbs, DocVerbs, OtherVerbs and DRagLint.CLI joined in this order: what was one unit up to 2.6.</returns>
    /// <exception cref="EInOutError">One of the units is not there.</exception>
    class function CliSource: string;
    /// <summary>The folder of the running tester exe (the engine home).</summary>
    /// <returns>Absolute path without a trailing delimiter.</returns>
    class function ExeDir: string;
    /// <summary>The black-box engine for process-route tests.</summary>
    /// <returns>DLTESTER_ENGINE_EXE when set, else the tree's
    /// src\cli\Win64\Debug\drag-lint.exe, else its third_party\dll-win64\drag-lint.exe, else ''.</returns>
    /// <exception cref="EDLPathError">Raised when DLTESTER_ENGINE_EXE names a file that is not there: the tree's own
    /// engine must never stand in for the one the caller asked for.</exception>
    /// <remarks>A test that needs it and gets '' FAILS (the runners' FATAL exit 2); it never
    /// passes vacuously.</remarks>
    class function EngineExe: string;
    /// <summary>The engine of a tree when nobody names one: its own build, else its deployed copy.</summary>
    /// <param name="pRepo">Root of the tree.</param>
    /// <returns>Full path; '' when the tree has neither. Never the engine of another checkout.</returns>
    class function DefaultEngine(const pRepo: string): string;
    /// <summary>The committed third_party\dll-win64\drag-lint.json, for a test about its text.</summary>
    /// <returns>Full path: the copy that DLBattery prepare keeps in a worktree (it puts a manifest without projects beside the engine), else the file itself.</returns>
    /// <remarks>Never start an engine with it that writes: it names the projects of the main checkout.</remarks>
    class function CommittedManifest: string;
    /// <summary>Where the engine releases stand that tests keep for good: outside C:\TEMP, so no clean-up takes them.</summary>
    /// <returns>DL_FROZEN_RELEASES, else %ProgramData%\drag-lint-tests; laid out as rel-VER\drag-lint-vVER-win64\drag-lint.exe.</returns>
    /// <remarks>Read only for the tests. The folder need not exist.</remarks>
    class function FrozenReleases: string;
    /// <summary>The last engine from before 1.63, for tests that read an index of that time.</summary>
    /// <returns>Its path; it need not exist.</returns>
    class function FrozenEngine: string;
    /// <summary>What to say when that engine is missing.</summary>
    /// <returns>One line with the path, what is then not tested and how to get it back; '' when it is there.</returns>
    class function FrozenEngineMissing: string;
  end;

  /// <summary>Raised when the harness cannot locate a path it needs.</summary>
  EDLPathError = class(Exception);

implementation

uses
  System.IOUtils;

const
  FROZEN_VERSION = '1.62.0-alpha';

var
  GRepoRoot: string;
  GExeDir: string; { taken at the start: while the engine runs in this process, ParamStr(0) names the engine (DLT.Engine) }

{ The first part of a tree that pDir does not have; '' = it is one. }
function MissingPart(const pDir: string): string;
begin
  Result:= TPath.Combine(pDir, 'rules');
  if not TDirectory.Exists(Result) then Exit;
  Result:= TPath.Combine(pDir, 'src\cli\drag-lint.dpr');
  if TFile.Exists(Result) then Result:= '';
end;

class function TDLPaths.RepoRoot: string;
var
  Dir: string;
begin
  if GRepoRoot <> '' then Exit(GRepoRoot);
  Dir:= GetEnvironmentVariable('DLTESTER_REPO');
  if Dir <> '' then
  begin
    Dir:= ExcludeTrailingPathDelimiter(TPath.GetFullPath(Dir));
    var Missing: string:= MissingPart(Dir);
    if Missing <> '' then
      raise EDLPathError.CreateFmt('DLTESTER_REPO names %s, but %s is missing', [Dir, Missing]);
    GRepoRoot:= Dir;
    Exit(GRepoRoot);
  end;
  Dir:= ExeDir;
  while Dir <> '' do
  begin
    if MissingPart(Dir) = '' then
    begin
      GRepoRoot:= Dir;
      Exit(GRepoRoot);
    end;
    var Parent: string:= ExcludeTrailingPathDelimiter(ExtractFileDir(Dir));
    if SameText(Parent, Dir) then Break;
    Dir:= Parent;
  end;
  raise EDLPathError.Create('DLTester: repository root not found above ' + ExeDir + ' (set DLTESTER_REPO)');
end;

class function TDLPaths.FrozenReleases: string;
begin
  Result:= GetEnvironmentVariable('DL_FROZEN_RELEASES');
  if Result = '' then Result:= TPath.Combine(GetEnvironmentVariable('ProgramData'), 'drag-lint-tests');
end;

class function TDLPaths.FrozenEngine: string;
begin
  Result:= TPath.Combine(FrozenReleases, Format('rel-%0:s\drag-lint-v%0:s-win64\drag-lint.exe', [FROZEN_VERSION]));
end;

class function TDLPaths.FrozenEngineMissing: string;
begin
  Result:= '';
  if TFile.Exists(FrozenEngine) then Exit;
  Result:= Format('MISSING-INPUT the engine %0:s: %1:s is not there, so the checks with an index from before 1.63 are SKIPPED. Unpack ' +
    'drag-lint-v%0:s-win64.zip of the GitHub release v%0:s into %2:s, or set DRAGLINT_OLD_EXE', [FROZEN_VERSION, FrozenEngine,
    ExtractFileDir(FrozenEngine)]);
end;

class function TDLPaths.Repo(const pRelative: string): string;
begin
  Result:= TPath.Combine(RepoRoot, pRelative);
end;

class function TDLPaths.CliSource: string;
const
  PARTS: array[0..7] of string = ('.Support', '.QueryVerbs', '.IndexRun', '.LintRun', '.UsesVerbs', '.DocVerbs', '.OtherVerbs', '');
begin
  Result:= '';
  for var Part: string in PARTS do
    Result:= Result + TFile.ReadAllText(Repo('src\cli\DRagLint.CLI' + Part + '.pas')) + sLineBreak;
end;

class function TDLPaths.ExeDir: string;
begin
  Result:= GExeDir;
end;

class function TDLPaths.EngineExe: string;
begin
  Result:= GetEnvironmentVariable('DLTESTER_ENGINE_EXE');
  if Result <> '' then
  begin
    if TFile.Exists(Result) then Exit;
    raise EDLPathError.Create('DLTESTER_ENGINE_EXE names an engine that is not there: ' + Result);
  end;
  Result:= DefaultEngine(RepoRoot);
end;

class function TDLPaths.CommittedManifest: string;
begin
  Result:= Repo('third_party\dll-win64\drag-lint.json.tracked');
  if not TFile.Exists(Result) then Result:= Repo('third_party\dll-win64\drag-lint.json');
end;

class function TDLPaths.DefaultEngine(const pRepo: string): string;
begin
  Result:= TPath.Combine(pRepo, 'src\cli\Win64\Debug\drag-lint.exe');
  if TFile.Exists(Result) then Exit;
  Result:= TPath.Combine(pRepo, 'third_party\dll-win64\drag-lint.exe');
  if not TFile.Exists(Result) then Result:= '';
end;

{ Units ask for the root in their initialization, where an exception ends the program without its message. }
procedure CheckNamedRepo;
const
  EXIT_WRONG_TREE = 3;
begin
  if GetEnvironmentVariable('DLTESTER_REPO') = '' then Exit;
  try
    TDLPaths.RepoRoot;
  except
    on E: EDLPathError do
    begin
      Writeln(ErrOutput, ExtractFileName(ParamStr(0)), ': FATAL ', E.Message);
      Halt(EXIT_WRONG_TREE);
    end;
  end;
end;

initialization
  GExeDir:= ExcludeTrailingPathDelimiter(ExtractFileDir(ParamStr(0)));
  CheckNamedRepo;

end.
