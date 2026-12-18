unit DRagLint.Console.Engine;

/// <summary>How the DL Console finds drag-lint.exe, reads its answers and respects a maintenance hold. The console
/// only ever SPAWNS the engine; it links no indexer, parser or lint code.</summary>
/// <remarks>No VCL. Every function may be called from any thread.</remarks>

interface

/// <summary>Finds the engine.</summary>
/// <param name="pHint">An explicit path (the --engine switch), or ''. A hint that does not exist is an error, not
/// a reason to take another engine.</param>
/// <param name="pHomeDir">The folder of the console exe.</param>
/// <param name="pTried">Receives every path looked at, in order.</param>
/// <returns>The full path, or '' when none exists.</returns>
/// <remarks>Order: the hint; beside the console; the sibling folder dll-win64. PATH is never searched: it has
/// resolved to a months-old engine before, whose answers looked valid.</remarks>
function LocateEngine(const pHint, pHomeDir: string; out pTried: TArray<string>): string;

/// <summary>Reads the database path out of <c>resolve-dbs --project X --json</c>.</summary>
/// <param name="pOutput">The captured output; notes before the JSON document are skipped.</param>
/// <returns>The database path, or '' when the output holds none.</returns>
function DbFromResolveJson(const pOutput: string): string;

/// <summary>The database the engine itself would create for a project that no manifest names.</summary>
/// <param name="pProject">Full path of the project file.</param>
/// <returns><c>&lt;project folder&gt;\_D-RAG\&lt;project base name&gt;.sqlite</c>; the file need not exist.</returns>
/// <remarks><c>resolve-dbs</c> only knows the projects of the manifest; <c>index --project</c> without --db writes here.</remarks>
function ConventionDb(const pProject: string): string;

/// <summary>Turns what the user typed into the argument string to run.</summary>
/// <param name="pText">The command box: with or without the leading drag-lint / drag-lint.exe.</param>
/// <returns>The arguments, trimmed, line breaks as blanks; '' when nothing is left.</returns>
function ArgsFromCommandText(const pText: string): string;

/// <summary>Says whether a maintenance hold (<c>drag-lint ide-release</c>) is in force.</summary>
/// <returns>'' when the engine may start; otherwise a sentence that names the owners and the seconds left.</returns>
function HoldNotice: string;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DragLint.Plugin.ProcRun,
  DRagLint.Core.EngineHold;

const
  ENGINE_BASE = 'drag-lint';
  ENGINE_FILE = ENGINE_BASE + '.exe';
  ENGINE_DIR = 'dll-win64';
  INDEX_DIR = '_D-RAG';
  INDEX_EXT = '.sqlite';

function LocateEngine(const pHint, pHomeDir: string; out pTried: TArray<string>): string;
var
  Home, Path: string;
begin
  Home := ExcludeTrailingPathDelimiter(pHomeDir);
  if pHint <> '' then
    pTried := [TPath.GetFullPath(pHint)]
  else
    pTried := [TPath.Combine(Home, ENGINE_FILE),
      TPath.Combine(TPath.Combine(TPath.GetDirectoryName(Home), ENGINE_DIR), ENGINE_FILE)];
  for Path in pTried do
    if TFile.Exists(Path) then
      Exit(Path);
  Result := '';
end;

function DbFromResolveJson(const pOutput: string): string;
var
  Start: Integer;
  Doc: TJSONValue;
begin
  Result := '';
  Start := JsonDocStart(pOutput);
  if Start = 0 then
    Exit;
  Doc := TJSONObject.ParseJSONValue(Copy(pOutput, Start, MaxInt).Trim);
  try
    if Doc is TJSONObject then
      Doc.TryGetValue<string>('db', Result);
  finally
    Doc.Free;
  end;
end;

function ConventionDb(const pProject: string): string;
begin
  Result := TPath.Combine(TPath.Combine(TPath.GetDirectoryName(pProject), INDEX_DIR),
    TPath.GetFileNameWithoutExtension(pProject) + INDEX_EXT);
end;

function ArgsFromCommandText(const pText: string): string;
var
  Name: string;
begin
  Result := pText.Replace(#13#10, ' ').Replace(#10, ' ').Trim;
  for Name in [ENGINE_FILE, ENGINE_BASE] do
    if SameText(Result, Name) or Result.StartsWith(Name + ' ', True) then
      Exit(Result.Substring(Length(Name)).Trim);
end;

function HoldNotice: string;
var
  SecondsLeft: Integer;
  Entry: TEngineHoldEntry;
  Owners: string;
begin
  if not EngineIsHeld(SecondsLeft) then
    Exit('');
  Owners := '';
  for Entry in EngineHoldEntries do
    Owners := Owners + (if Owners = '' then '' else ', ') + Entry.Owner;
  Result := Format('engine held for maintenance by %s for %d s more; not started', [Owners, SecondsLeft]);
end;

end.
