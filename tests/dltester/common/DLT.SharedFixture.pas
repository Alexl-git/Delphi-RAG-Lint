unit DLT.SharedFixture;

/// <summary>Fixtures that many tests only read, made once per run: a folder any tester process of the run can use, and an index of a folder of tests\lint-project.</summary>
/// <remarks>DLBattery.exe names the folder of the run in DLTESTER_SHARED_DIR and deletes it at the end; a tester started by hand shares within its own
/// process. The first caller makes the folder under a machine-wide mutex, the others wait for it. Read only: the content of every .sqlite file is kept when it
/// is made, and each later caller compares it, so a test that writes into a shared index is red instead of changing what the next test sees.</remarks>

interface

uses
  System.SysUtils;

const
  /// <summary>The environment variable with the folder of the run.</summary>
  SHARED_DIR_ENV = 'DLTESTER_SHARED_DIR';

type
  /// <summary>A shared fixture could not be made, or a test has changed it.</summary>
  EDLSharedFixture = class(Exception);

  /// <summary>An index of one folder of tests\lint-project.</summary>
  TDLIndexedFolder = record
    /// <summary>The folder all the rest lies in.</summary>
    Root: string;
    /// <summary>The copy of the fixture's sources that was indexed.</summary>
    Src: string;
    /// <summary>The index.</summary>
    Db: string;
    /// <summary>The index of its sub-folder lib, the platform library of the fixture; 'none' without one.</summary>
    LibDb: string;
    /// <summary>A lint configuration without content.</summary>
    Config: string;
    /// <summary>lint-all of the index with the rules of this checkout and the empty configuration.</summary>
    /// <param name="pMore">More arguments, such as --rule and an id.</param>
    /// <returns>The findings as the engine wrote them, JSON.</returns>
    function Lint(const pMore: TArray<string>): string;
  end;

  /// <summary>The fixtures of the run.</summary>
  TDLSharedFixture = class
  public
    /// <summary>Where a fixture lies, whether it is made or not.</summary>
    /// <param name="pName">Its name: letters, digits, '-', '_' and '.'.</param>
    /// <returns>The folder.</returns>
    class function PathOf(const pName: string): string; static;
    /// <summary>The fixture, made when it is not there.</summary>
    /// <param name="pName">Its name; the same name always means the same content.</param>
    /// <param name="pMake">Fills the empty folder it gets; called at most once per run unless it raises.</param>
    /// <returns>The folder. Nothing in it may be changed.</returns>
    /// <exception cref="EDLSharedFixture">An index in it is no longer what pMake wrote, or another process took longer than the limit.</exception>
    class function Folder(const pName: string; const pMake: TProc<string>): string; static;
    /// <summary>The index of a folder of tests\lint-project. A sub-folder lib is indexed first, as the library.</summary>
    /// <param name="pFolder">Its name below tests\lint-project.</param>
    /// <returns>Where everything is.</returns>
    /// <exception cref="EDLSharedFixture">As for Folder, or the engine wrote no index.</exception>
    class function LintProject(const pFolder: string): TDLIndexedFolder; static;
  end;

implementation

uses
  Winapi.Windows,
  System.Hash,
  System.IOUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  WAIT_LIMIT_MS = 1_800_000;
  DONE_FILE = '.made';     // written last: a folder without it was cut off
  LIB_DIR = 'lib';
  NAME_HASH_CHARS = 8;

function TDLIndexedFolder.Lint(const pMore: TArray<string>): string;
begin
  Result:= TDLEngine.Run(TArray<string>.Create('lint-all', '--db', Db, '--library-db', LibDb, '--json', '--quiet', '--config', Config,
    '--rules-dir', TDLPaths.Repo('rules')) + pMore, Root).StdOut;
end;

{ One line per index: file name and hash. }
function IndexesOf(const pDir: string): string;
begin
  Result:= '';
  for var F: string in TDirectory.GetFiles(pDir, '*.sqlite', TSearchOption.soAllDirectories) do
    Result:= Result + ExtractRelativePath(IncludeTrailingPathDelimiter(pDir), F) + ' ' + THashSHA2.GetHashStringFromFile(F) + sLineBreak;
end;

class function TDLSharedFixture.PathOf(const pName: string): string;
begin
  var Base: string:= GetEnvironmentVariable(SHARED_DIR_ENV);
  if Base = '' then Base:= TPath.Combine(TDLWorkDir.Root, 'shared');
  { another engine makes another index }
  Result:= TPath.Combine(Base, pName + '-' + THashSHA2.GetHashString(TDLPaths.EngineExe.ToLower).Substring(0, NAME_HASH_CHARS));
end;

{ Under the mutex of pDir. }
procedure MakeOrCheck(const pDir: string; const pMake: TProc<string>);
begin
  var Done: string:= TPath.Combine(pDir, DONE_FILE);
  if TFile.Exists(Done) then
  begin
    var Now: string:= IndexesOf(pDir);
    if TFile.ReadAllText(Done) <> Now then
      raise EDLSharedFixture.CreateFmt('a test has changed the shared fixture %s: made %s now %s', [pDir, TFile.ReadAllText(Done), Now]);
    Exit;
  end;
  if TDirectory.Exists(pDir) then TDirectory.Delete(pDir, True);
  TDirectory.CreateDirectory(pDir);
  pMake(pDir);
  TFile.WriteAllText(Done, IndexesOf(pDir), TEncoding.UTF8);
end;

class function TDLSharedFixture.Folder(const pName: string; const pMake: TProc<string>): string;
begin
  Result:= PathOf(pName);
  var Mutex: THandle:= CreateMutex(nil, False, PChar('Global\DLTester.shared.' + THashSHA2.GetHashString(Result.ToLower)));
  if Mutex = 0 then RaiseLastOSError;
  try
    var Wait: DWORD:= WaitForSingleObject(Mutex, WAIT_LIMIT_MS);
    if (Wait <> WAIT_OBJECT_0) and (Wait <> WAIT_ABANDONED) then raise EDLSharedFixture.CreateFmt('waited too long for the shared fixture %s', [Result]);
    try
      MakeOrCheck(Result, pMake);
    finally
      ReleaseMutex(Mutex); // dl:ok ignored-must-use-result -- fails only for a thread that does not own the mutex, and this one does
    end;
  finally
    CloseHandle(Mutex);
  end;
end;

procedure Index(const pSource, pDb, pLibDb, pWorkDir: string);
begin
  TDLEngine.Run(['index', pSource, '--db', pDb, '--library-db', pLibDb], pWorkDir);
  if not TFile.Exists(pDb) then raise EDLSharedFixture.CreateFmt('no index of %s', [pSource]);
end;

class function TDLSharedFixture.LintProject(const pFolder: string): TDLIndexedFolder;
begin
  Result.Root:= PathOf('lint-' + pFolder);
  Result.Src:= TPath.Combine(Result.Root, 'src');
  Result.Db:= TPath.Combine(Result.Root, 'm.sqlite');
  Result.LibDb:= 'none';
  Result.Config:= TPath.Combine(Result.Root, 'empty.json');
  var Source: string:= TDLPaths.Repo('tests\lint-project\' + pFolder);
  if TDirectory.Exists(TPath.Combine(Source, LIB_DIR)) then Result.LibDb:= TPath.Combine(Result.Root, 'lib.sqlite');
  var Made: TDLIndexedFolder:= Result;
  Folder('lint-' + pFolder, procedure(pDir: string)
    begin
      TDirectory.Copy(Source, Made.Src);
      TFile.WriteAllText(Made.Config, '{}', TEncoding.ASCII);
      if Made.LibDb <> 'none' then
      begin
        TDirectory.Move(TPath.Combine(Made.Src, LIB_DIR), TPath.Combine(pDir, LIB_DIR));
        Index(TPath.Combine(pDir, LIB_DIR), Made.LibDb, 'none', pDir);
      end;
      Index(Made.Src, Made.Db, Made.LibDb, pDir);
    end);
end;

end.
