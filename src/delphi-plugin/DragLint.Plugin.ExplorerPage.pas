unit DragLint.Plugin.ExplorerPage;

{ drag-lint 2.0 -- the IDE-free half of drag-lint > Generate & Export > Project Explorer...: where the page stands, the engine
  command lines, when the page must be written again, and what to say when the engine cannot write it. The menu handler is
  DragLint.Plugin.Editor.InvokeProjectExplorer. No ToolsAPI here, so a console test can check it against the engine. }

interface

/// <summary>The page of an index: the same folder and base name, extension .explorer.html.</summary>
/// <param name="pDb">The project index.</param>
/// <returns>The full path of the page.</returns>
function ExplorerPagePath(const pDb: string): string;

/// <summary>The command line that writes the page.</summary>
/// <param name="pExe">drag-lint.exe.</param>
/// <param name="pDb">The project index.</param>
/// <param name="pOutput">The file to write.</param>
/// <returns>A quoted command line.</returns>
function ExplorerCmdLine(const pExe, pDb, pOutput: string): string;

/// <summary>The command line whose JSON answer says how many indexed files changed since the index was built.</summary>
/// <param name="pExe">drag-lint.exe.</param>
/// <param name="pDb">The project index.</param>
/// <returns>A quoted command line; its output goes to ExplorerChangedFiles.</returns>
function ExplorerFreshnessCmdLine(const pExe, pDb: string): string;

/// <summary>Reads the number of changed files from the answer of ExplorerFreshnessCmdLine.</summary>
/// <param name="pOutput">stdout and stderr, in any mixture.</param>
/// <returns>The number of changed files; 0 when the index is current or the answer does not say.</returns>
function ExplorerChangedFiles(const pOutput: string): Integer;

/// <summary>Whether an existing page can be shown as it is.</summary>
/// <param name="pPage">The page.</param>
/// <param name="pDb">The index it was made from; its -wal file counts too when it holds data.</param>
/// <param name="pExe">The engine: a newer one may write another page.</param>
/// <returns>True when the page is newer than the index and the engine; False also when a file time cannot be read.</returns>
function IsExplorerPageCurrent(const pPage, pDb, pExe: string): Boolean;

/// <summary>Why the engine wrote no page, in words for a message box.</summary>
/// <param name="pExit">The exit code; not 0.</param>
/// <param name="pOutput">stdout and stderr of the run.</param>
/// <returns>The reason, without the usage line.</returns>
function ExplorerFailureMessage(pExit: Integer; const pOutput: string): string;

/// <summary>The index the Project Explorer of the active project shows, and offers to build when it is missing.</summary>
/// <param name="pManifestDb">The DB the manifest names for the project ('' = no unique section); it may not exist yet.</param>
/// <param name="pReaderDbs">What the readers resolve (ResolveActiveIndexDbs), primary first. With no project index this
/// holds only the platform library and the extra index DBs.</param>
/// <param name="pNotProjectDbs">DBs that are never the project's own index: the platform library and Settings.IndexDbs.
/// Compared by full path, case ignored.</param>
/// <param name="pTemplateDb">The project's DbPathTemplate path (PrimaryDbForProject), by default
/// &lt;projdir&gt;\_D-RAG\&lt;projname&gt;.sqlite -- the place resolve-dbs names and the engine writes.</param>
/// <returns>pManifestDb when set; else the first of pReaderDbs that is not in pNotProjectDbs; else pTemplateDb.</returns>
/// <remarks>PLUGINFIX24 contract: the Explorer shows the PROJECT, never the library. A project without an index gets the
/// "has no index yet" question for pTemplateDb (Yes builds it there, No writes nothing), however many library or extra
/// DBs resolve. Pure.</remarks>
function ExplorerProjectDb(const pManifestDb: string; const pReaderDbs, pNotProjectDbs: TArray<string>;
  const pTemplateDb: string): string;

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions;

const
  PAGE_EXT = '.explorer.html';
  WAL_SUFFIX = '-wal';
  EXIT_USAGE = 2;

function ExplorerPagePath(const pDb: string): string;
begin
  Result:= ChangeFileExt(pDb, PAGE_EXT);
end;

function ExplorerCmdLine(const pExe, pDb, pOutput: string): string;
begin
  Result:= Format('"%s" explorer --db "%s" --output "%s"', [pExe, pDb, pOutput]);
end;

function ExplorerFreshnessCmdLine(const pExe, pDb: string): string;
begin
  Result:= Format('"%s" sql --query "SELECT 1" --db "%s" --json', [pExe, pDb]);
end;

function ExplorerChangedFiles(const pOutput: string): Integer;
begin
  Result:= 0;
  if TRegEx.IsMatch(pOutput, '"stale":\s*true') then
    Result:= StrToIntDef(TRegEx.Match(pOutput, '(?<="stale_files":)\s*\d+').Value.Trim, 0);
end;

function IsExplorerPageCurrent(const pPage, pDb, pExe: string): Boolean;
var
  Made, Changed: TDateTime;
begin
  Result:= FileAge(pPage, Made) and FileAge(pDb, Changed) and (Changed < Made) and FileAge(pExe, Changed) and (Changed < Made);
  if Result and FileAge(pDb + WAL_SUFFIX, Changed) and (TFile.GetSize(pDb + WAL_SUFFIX) > 0) then
    Result:= Changed < Made;
end;

function ExplorerFailureMessage(pExit: Integer; const pOutput: string): string;
begin
  var Reason:= TRegEx.Match(pOutput, '(?m)^(?:ERROR: )?explorer: ([^\r\n]*)');
  if Reason.Success then
    Result:= Reason.Groups[1].Value
  else if pExit = EXIT_USAGE then
    Result:= 'this drag-lint.exe is too old for Project Explorer. Version 2.0 or later is needed.'
  else
    Result:= Format('drag-lint ended with exit code %d.', [pExit]) + sLineBreak + pOutput.Trim;
end;

function ExplorerProjectDb(const pManifestDb: string; const pReaderDbs, pNotProjectDbs: TArray<string>;
  const pTemplateDb: string): string;
begin
  if pManifestDb <> '' then Exit(pManifestDb);
  for var Db: string in pReaderDbs do
  begin
    var Own: Boolean:= True;
    for var Other: string in pNotProjectDbs do
      if SameText(ExpandFileName(Db), ExpandFileName(Other)) then Own:= False;
    if Own then Exit(Db);
  end;
  Result:= pTemplateDb;
end;

end.
