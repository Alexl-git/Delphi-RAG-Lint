unit DRagLint.CLI.ConfigAnchor;

{ drag-lint 1.53 (lane BUGS; docs\INBOX-lint-all-db-copy-misses-project-config.md): the lint config of
  the project an index was BUILT FROM. `lint-all --db <copy>` names no file and no project, and a copy in
  a scratch folder has no drag-lint-lint.json at or above it, so the project's rulings were dropped with
  no word. The index itself names its project: the project_tag stamp plus the indexed project source
  (.dpr / .dpk). DRagLint.CLI.LoadLintConfig asks here after the DB-folder walk and before the CWD. }

interface

uses
  DRagLint.Core.Interfaces;

/// <summary>The index that anchors a run no file names.</summary>
/// <param name="pDbPath">--db value, or ''.</param>
/// <param name="pFile">The file the run is about (any of its names), or ''.</param>
/// <returns>pDbPath, or '' when a file names the run (the file is the more specific anchor).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Support.LoadLintConfig (DRagLint.CLI.Support.pas)</para>
/// <para>Returns: if pFile = '' then pDbPath</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DbWhenNoFile(const pDbPath, pFile: string): string;

/// <summary>The project-settings folder of a run: the one already resolved, else that of the project
/// the index was built from.</summary>
/// <param name="pAnchor">The folder already resolved, or ''.</param>
/// <param name="pDbPath">The anchoring index, or ''.</param>
/// <returns>The folder, or ''.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Support.LoadLintConfig (DRagLint.CLI.Support.pas)</para>
/// <para>Calls: DRagLint.CLI.ConfigAnchor.IndexedProjectFile, DRagLint.Project.Settings.TProjectSettings.ResolveAnchor</para>
/// <para>Returns: pAnchor; TProjectSettings.ResolveAnchor('', IndexedProjectFile(pDbPath), '', '')</para>
/// <seealso cref="DRagLint.CLI.ConfigAnchor.IndexedProjectFile"/>
/// <seealso cref="DRagLint.Project.Settings.TProjectSettings.ResolveAnchor"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SettingsAnchorOr(const pAnchor, pDbPath: string): string;

/// <summary>The lint config of a run: the one already found, else the nearest drag-lint-lint.json at or
/// above the project (in each folder, then in its _D-RAG).</summary>
/// <param name="pPath">The config already found, or ''.</param>
/// <param name="pProject">--project value; '' = the project pDbPath was indexed from.</param>
/// <param name="pDbPath">The anchoring index, or '' (then pPath is the answer).</param>
/// <returns>The config path, or '' when there is none.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.ConfigAnchor.ConfigOfIndex (DRagLint.CLI.ConfigAnchor.pas), DRagLint.CLI.Support.LoadLintConfig (DRagLint.CLI.Support.pas)</para>
/// <para>Calls: DRagLint.CLI.ConfigAnchor.IndexedProjectFile, DRagLint.CLI.RuleScope.FindConfigAbove, System.SysUtils.ExtractFilePath, System.SysUtils.StringReplace</para>
/// <para>Returns: if ProjectFile = '' then ''</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.ConfigAnchor.IndexedProjectFile"/>
/// <seealso cref="DRagLint.CLI.RuleScope.FindConfigAbove"/>
/// <seealso cref="System.SysUtils.ExtractFilePath"/>
/// <seealso cref="System.SysUtils.StringReplace"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ConfigPathOr(const pPath, pProject, pDbPath: string): string;

/// <summary>The lint config that belongs to an index: the one above the index file, else the one of the project it was built from.</summary>
/// <param name="pDbPath">The index file.</param>
/// <returns>The config path, or '' when there is none.</returns>
function ConfigOfIndex(const pDbPath: string): string;

/// <summary>The project source file (.dpr / .dpk / .lpr) an index was built from.</summary>
/// <param name="pDbPath">The index.</param>
/// <returns>The file, or '' when pDbPath is not a project index, cannot be opened, names no single
/// project file, or that file is not on this machine.</returns>
/// <remarks>
/// Opens the index once per pDbPath (the answer is cached). Not thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.ConfigAnchor.ConfigOfWorkingFolder (DRagLint.CLI.ConfigAnchor.pas), DRagLint.CLI.ConfigAnchor.ConfigPathOr (DRagLint.CLI.ConfigAnchor.pas), DRagLint.CLI.ConfigAnchor.SettingsAnchorOr (DRagLint.CLI.ConfigAnchor.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.LoadSiblingNameToDb (DRagLint.CLI.LintRun.pas) (+1 more)</para>
/// <para>Calls: DRagLint.CLI.ConfigAnchor.LoadIndexFacts</para>
/// <para>Returns: GProjectFile</para>
/// <seealso cref="DRagLint.CLI.ConfigAnchor.LoadIndexFacts"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IndexedProjectFile(const pDbPath: string): string;

/// <summary>2.4 STALEREIDX24: the project source file (.dpr / .dpk / .lpr) an OPEN index was built from -- without the
/// freshness notes an open by path prints, so a caller can decide on a refresh before any note is said.</summary>
/// <param name="pStore">An open index; nil answers ''.</param>
/// <returns>The file, or '' when the index has no project tag, names no single project file, or that file is not on
/// this machine (the same answer as IndexedProjectFile).</returns>
function ProjectFileOfStore(const pStore: ISymbolStore): string;

/// <summary>The nearest drag-lint-lint.json at or above an anchor (in each folder, then in its
/// _D-RAG).</summary>
/// <param name="pAnchor">A file or a folder; '/' is read as '\'; '' answers ''.</param>
/// <returns>The config path, or '' when there is none up to the drive root.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Support.LoadLintConfig (DRagLint.CLI.Support.pas)</para>
/// <para>Calls: DRagLint.CLI.RuleScope.FindConfigAbove, System.SysUtils.ExtractFilePath, System.SysUtils.StringReplace</para>
/// <para>Returns: FindConfigAbove(if TDirectory.Exists(Full) then Full else ExtractFilePath(Full))</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.RuleScope.FindConfigAbove"/>
/// <seealso cref="System.SysUtils.ExtractFilePath"/>
/// <seealso cref="System.SysUtils.StringReplace"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ConfigAboveAnchor(const pAnchor: string): string;

/// <summary>Says on stderr, once per process, that the rulings of an index's project could not be
/// found: no config was found, it IS a project index, but its project is not on this machine.</summary>
/// <param name="pPath">The config found, or ''.</param>
/// <param name="pProject">--project value, or ''.</param>
/// <param name="pDbPath">The anchoring index, or ''.</param>
/// <remarks>
/// Silent with a config or a --project, for a folder-scan index, for a project that is here but
/// has no config, and under --quiet / --json / --format sarif (TManifestIO.QuietNoManifest). Not
/// thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Support.LoadLintConfig (DRagLint.CLI.Support.pas)</para>
/// <para>Calls: DRagLint.CLI.ConfigAnchor.LoadIndexFacts, System.SysUtils.ExcludeTrailingPathDelimiter, System.SysUtils.ExtractFilePath, System.SysUtils.Format/2, System.SysUtils.GetCurrentDir, Writeln</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.ConfigAnchor.LoadIndexFacts"/>
/// <seealso cref="System.SysUtils.ExcludeTrailingPathDelimiter"/>
/// <seealso cref="System.SysUtils.ExtractFilePath"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <seealso cref="System.SysUtils.GetCurrentDir"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure NoteNoLintConfig(const pPath, pProject, pDbPath: string);

/// <summary>The drag-lint-lint.json of the working folder, for a run that belongs to no known project.</summary>
/// <param name="pProject">--project value, or ''.</param>
/// <param name="pDbPath">The index of the run, or ''.</param>
/// <returns>The full path; '' when there is none, or when the run belongs to a project: the project's own settings count, and a project
/// without any has the default rules, wherever the command is started.</returns>
/// <remarks>A file left aside for that reason is named by LintSettingsLine.</remarks>
function ConfigOfWorkingFolder(const pProject, pDbPath: string): string;

/// <summary>Keeps which lint settings the run took, for LintSettingsLine.</summary>
/// <param name="pPath">The settings file, or ''.</param>
/// <param name="pProfile">The profile, or ''.</param>
/// <param name="pProfileSource">Where the profile was named, for the user.</param>
/// <param name="pProject">--project value, or ''.</param>
/// <param name="pDbPath">The index of the run, or ''; it names the project when pProject is ''.</param>
procedure NoteLintSettings(const pPath, pProfile, pProfileSource, pProject, pDbPath: string);

/// <summary>True when the last LoadLintConfig took a settings file.</summary>
/// <returns>False for the default rules.</returns>
function HasLintSettingsFile: Boolean;

/// <summary>Which lint settings the last LoadLintConfig took: the file or the default rules, the profile and who named it, and a settings
/// file of the working folder that was left aside. 2.13: a file that stands in a folder above the project says so.</summary>
/// <returns>One line, such as 'settings: C:\App\drag-lint-lint.json, profile strict (--profile)'.</returns>
function LintSettingsLine: string;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.IOUtils
  , DRagLint.Index.Manifest
  , DRagLint.Project.Coherence // dl:unit DRagLint.Project.Coherence accepted -- PROJECT_TAG_KEY is the key the coherence check reads; the anchor must use the same name, so it travels with that unit
  , DRagLint.Project.Settings
  , DRagLint.CLI.Common
  , DRagLint.CLI.RuleScope
  ;

const
  LINT_CONFIG_FILE = 'drag-lint-lint.json';

var
  { The answer for GDb: its project tag ('' = not a project index) and project file. }
  GDb         : string;
  GTag        : string;
  GProjectFile: string;
  GNoted      : Boolean;
  { What LintSettingsLine tells. }
  GSettings   : string;
  GHasFile    : Boolean;
  GLeftAside  : string;

{ The one indexed project source named pTag; '' when there is none, or when the candidates sit in
  different folders (then no folder is THE project's). A .dpr and a .dpk side by side are one folder. }
function FindProjectFile(const pStore: ISymbolStore; const pTag: string): string;
begin
  Result:= '';
  for var Fid in pStore.GetAllFileIds do
  begin
    var FileName: string:= pStore.GetFilePath(Fid);
    if not MatchText(ExtractFileExt(FileName), ['.dpr', '.dpk', '.lpr']) then Continue;
    if not SameText(SanitizeProjectTag(TPath.GetFileNameWithoutExtension(FileName)), pTag) then Continue;
    if (Result <> '') and not SameText(ExtractFilePath(Result), ExtractFilePath(FileName)) then Exit('');
    Result:= FileName;
  end;
end;

function ProjectFileOfStore(const pStore: ISymbolStore): string;
begin
  Result:= '';
  if not Assigned(pStore) then Exit;
  var Tag: string:= Trim(pStore.GetMetaValue(PROJECT_TAG_KEY));
  if Tag = '' then Exit;
  Result:= FindProjectFile(pStore, Tag);
  if not TFile.Exists(Result) then
    Result:= '';
end;

procedure LoadIndexFacts(const pDbPath: string);
begin
  if SameText(GDb, pDbPath) then Exit;
  GDb:= pDbPath;
  GTag:= '';
  GProjectFile:= '';
  if not TFile.Exists(pDbPath) then Exit;
  var IsOpen: Boolean;
  var Store: ISymbolStore:= OpenReadOnlyStore(pDbPath, IsOpen, {AQuiet=}True);
  if not IsOpen then Exit;
  GTag:= Trim(Store.GetMetaValue(PROJECT_TAG_KEY));
  if GTag = '' then Exit;
  GProjectFile:= FindProjectFile(Store, GTag);
  if not TFile.Exists(GProjectFile) then GProjectFile:= '';
end;

function IndexedProjectFile(const pDbPath: string): string;
begin
  LoadIndexFacts(pDbPath);
  Result:= GProjectFile;
end;

function ConfigAboveAnchor(const pAnchor: string): string;
begin
  if pAnchor = '' then Exit('');
  var Full: string:= TPath.GetFullPath(StringReplace(pAnchor, '/', '\', [rfReplaceAll]));
  Result:= FindConfigAbove(if TDirectory.Exists(Full) then Full else ExtractFilePath(Full));
end;

function DbWhenNoFile(const pDbPath, pFile: string): string;
begin
  Result:= if pFile = '' then pDbPath else '';
end;

function SettingsAnchorOr(const pAnchor, pDbPath: string): string;
begin
  Result:= pAnchor;
  if (Result = '') and (pDbPath <> '') then Result:= TProjectSettings.ResolveAnchor('', IndexedProjectFile(pDbPath), '', '');
end;

function ConfigPathOr(const pPath, pProject, pDbPath: string): string;
begin
  if (pPath <> '') or (pDbPath = '') then Exit(pPath);
  var ProjectFile: string:= if pProject <> '' then TPath.GetFullPath(StringReplace(pProject, '/', '\', [rfReplaceAll]))
    else IndexedProjectFile(pDbPath);
  Result:= if ProjectFile = '' then '' else FindConfigAbove(ExtractFilePath(ProjectFile));
end;

function ConfigOfIndex(const pDbPath: string): string;
begin
  Result:= ConfigPathOr(FindConfigAbove(ExtractFilePath(pDbPath)), '', pDbPath);
end;

procedure NoteNoLintConfig(const pPath, pProject, pDbPath: string);
begin
  if (pPath + pProject <> '') or (pDbPath = '') or TManifestIO.QuietNoManifest then Exit;
  LoadIndexFacts(pDbPath);
  if GNoted or (GTag = '') or (GProjectFile <> '') then Exit;
  GNoted:= True;
  Writeln(ErrOutput, Format('drag-lint: note: no drag-lint-lint.json was found for %s (looked in %s and above it, and in %s); ' +
    'it is the index of project %s, whose project file was not found on this machine, so that project''s lint rulings are NOT applied. ' +
    'Pass --config <drag-lint-lint.json> or --project <%s.dproj> (--quiet hides this note).',
    [pDbPath, ExcludeTrailingPathDelimiter(ExtractFilePath(TPath.GetFullPath(pDbPath))), GetCurrentDir, GTag, GTag]));
end;

function ConfigOfWorkingFolder(const pProject, pDbPath: string): string;
begin
  GLeftAside:= '';
  Result:= TPath.Combine(GetCurrentDir, LINT_CONFIG_FILE);
  if not TFile.Exists(Result) then Exit('');
  if (pProject = '') and ((pDbPath = '') or (IndexedProjectFile(pDbPath) = '')) then Exit;
  GLeftAside:= Result;
  Result:= '';
end;

{ A settings file of a folder above the project is one that other projects share. }
function AboveProject(const pPath, pProject, pDbPath: string): Boolean;
begin
  var ProjectFile: string:= if pProject <> '' then TPath.GetFullPath(pProject) else IndexedProjectFile(pDbPath);
  if (pPath = '') or (ProjectFile = '') then Exit(False);
  var Folder: string:= ExtractFilePath(TPath.GetFullPath(pPath));
  if SameText(ExtractFileName(ExcludeTrailingPathDelimiter(Folder)), '_D-RAG') then Folder:= ExtractFilePath(ExcludeTrailingPathDelimiter(Folder));
  var ProjectFolder: string:= ExtractFilePath(ProjectFile);
  Result:= not SameText(Folder, ProjectFolder) and StartsText(Folder, ProjectFolder);
end;

function HasLintSettingsFile: Boolean;
begin
  Result:= GHasFile;
end;

procedure NoteLintSettings(const pPath, pProfile, pProfileSource, pProject, pDbPath: string);
begin
  GHasFile:= pPath <> '';
  GSettings:= 'settings: ' + (if pPath = '' then 'the default rules, the project has no ' + LINT_CONFIG_FILE else TPath.GetFullPath(pPath));
  if AboveProject(pPath, pProject, pDbPath) then GSettings:= GSettings + ' (of a folder above the project)';
  if pProfile <> '' then GSettings:= GSettings + Format(', profile %s (%s)', [pProfile, pProfileSource]);
end;

function LintSettingsLine: string;
begin
  Result:= GSettings;
  if GLeftAside <> '' then
    Result:= Result + Format('. Not used: %s of the working folder, it is not the project''s (--config uses it)', [GLeftAside]);
end;

end.
