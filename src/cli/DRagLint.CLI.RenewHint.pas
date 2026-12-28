unit DRagLint.CLI.RenewHint;

{ 2.7 HINTS27: the ONE place that words the command which renews an index. Every hint that used to say
  `index --project <file.dproj>` asks here: a database a manifest section writes is renewed by that
  section; else by the project file that is really on disk (.dproj, .dpr or .dpk). }

interface

uses
  DRagLint.Core.Interfaces,  // dl:unit DRagLint.Core.Interfaces accepted -- the store owns the key of its libraries; this unit only reads it
  DRagLint.Index.Freshness;

const
  /// <summary>schema_meta key: which project file and which typed options the last complete index run of a project had
  /// (TIndexBuildOptions.AsMark). Missing in an index an engine before 2.11 made.</summary>
  INDEX_BUILD_META_KEY = 'index_build_options';

type
  /// <summary>What the user typed to choose the build an index describes. A renewal repeats it: without it the project would be
  /// read for another platform or configuration, which reads every file again and gives another index.</summary>
  /// <remarks>Only what was typed. What the engine took from the .dproj stays empty, so that a change there counts.</remarks>
  TIndexBuildOptions = record
    /// <summary>'.dproj', '.dpr' or '.dpk': the project file the run was given; '' = not known.</summary>
    ProjectExt    : string;
    /// <summary>--platform, or ''.</summary>
    Platform      : string;
    /// <summary>--build-config, or ''.</summary>
    Config        : string;
    /// <summary>--target-compiler, or ''.</summary>
    TargetCompiler: string;
    /// <summary>--no-preprocess was given.</summary>
    NoPreprocess  : Boolean;
    /// <summary>The text for schema_meta.</summary>
    /// <returns>'ext=.dproj;platform=Win32;config=Release;target=37;pp=0', the empty parts left out.</returns>
    function AsMark: string;
    /// <summary>The options for a command line.</summary>
    /// <returns>' --platform "Win32"' and so on, each with a leading blank; '' when nothing was typed.</returns>
    function AsArgs: string;
    /// <summary>Reads the text of AsMark.</summary>
    /// <param name="pMark">The stored text; '' gives an empty record.</param>
    /// <returns>The options; a value that is no plain word (a quote, a control character) is left out, because it goes into a
    /// command line.</returns>
    class function OfMark(const pMark: string): TIndexBuildOptions; static;
  end;

/// <summary>The options the index was built with, for the command line of a renewal.</summary>
/// <param name="pStore">The open index, or nil.</param>
/// <param name="pWithLibraries">False: the caller names the libraries itself.</param>
/// <returns>TIndexBuildOptions.AsArgs of the stored mark, and --library-db for each library the calls were resolved with; '' without
/// both.</returns>
/// <remarks>A run without the library resolves every call anew, and the next run with it does so again. An index whose library comes from
/// "libraryResolve" of the configuration finds it there, so none is named for it.</remarks>
function StoredBuildArgs(const pStore: ISymbolStore; pWithLibraries: Boolean = True): string;

/// <summary>A library the index was resolved with and that is not on disk any more.</summary>
/// <param name="pStore">The open index, or nil.</param>
/// <returns>'its library X does not exist any more ...', for a message; '' when all are there. A renewal must not run then: it would
/// resolve in another way.</returns>
function LibraryGone(const pStore: ISymbolStore): string;

/// <summary>Opens an index for a look at what it says about itself.</summary>
/// <param name="pDb">The database.</param>
/// <returns>The index, read-only; nil when there is no such file or it cannot be opened.</returns>
function ReadableIndex(const pDb: string): ISymbolStore;

/// <summary>LibraryGone of an index that is not open.</summary>
/// <param name="pDb">The database.</param>
/// <returns>'' also when it does not exist or cannot be opened. It is closed again before the return.</returns>
function LibraryGoneOfDb(const pDb: string): string;

/// <summary>StoredBuildArgs of an index that is not open.</summary>
/// <param name="pDb">The database.</param>
/// <param name="pWithLibraries">False: the caller names the libraries itself.</param>
/// <returns>'' also when it does not exist yet or cannot be opened. It is closed again before the return.</returns>
function BuildArgsOfDb(const pDb: string; pWithLibraries: Boolean = True): string;

/// <summary>The options an index that is not open was built with.</summary>
/// <param name="pDb">The database.</param>
/// <returns>An empty record when it does not exist, cannot be opened, or was built before 2.11. It is closed again before the return.</returns>
function BuildOptionsOfDb(const pDb: string): TIndexBuildOptions;

/// <summary>The project file an index was built from, when a project source it holds is known.</summary>
/// <param name="pStore">The open index.</param>
/// <param name="pSource">The .dpr / .dpk the index holds, or ''.</param>
/// <returns>The file beside pSource with the ending the mark names, without a mark the .dproj; pSource when that one is not on disk.</returns>
/// <remarks>A .dproj is never a row of the index, so the index alone would always name the .dpr.</remarks>
function BuiltFromProject(const pStore: ISymbolStore; const pSource: string): string;

/// <summary>The arguments (without the leading "drag-lint ") of the command that renews one index.</summary>
/// <param name="ADbPath">The database the hint is about. May be missing on disk.</param>
/// <param name="AStore">That database open, or nil. Read only for its scan type and project tag.</param>
/// <param name="AOptions">Appended as given, with its leading blank (' --rebuild', ' --resolve-only').</param>
/// <param name="AProject">The project file the caller knows, or ''.</param>
/// <returns>'index --all --only A[,B]' when manifest sections write ADbPath; else
/// 'index --project "file" --db "db"' for a project file that exists; else 'index &lt;dir&gt; --db "db"' for a
/// folder index and 'index --project &lt;file.dproj|.dpr|.dpk&gt; --db "db"' when nothing names the project.</returns>
/// <remarks>Loads the machine manifest; an unreadable one counts as none.</remarks>
function RenewIndexArgs(const ADbPath: string; const AStore: ISymbolStore = nil; const AOptions: string = '';
  const AProject: string = ''): string;

/// <summary>The "index is stale" note, naming the command of RenewIndexArgs.</summary>
/// <param name="AReport">The freshness probe's answer.</param>
/// <param name="AStore">The probed database, open.</param>
/// <param name="ADbPath">Its path.</param>
/// <returns>'' unless AReport says stale.</returns>
function StaleIndexNote(const AReport: TFreshnessReport; const AStore: ISymbolStore; const ADbPath: string): string;

/// <summary>Makes the hints read the manifest the run was given with --config, and name it.</summary>
/// <param name="APath">The --config file; '' = the machine and local manifests.</param>
/// <remarks>Process-wide; set once, before the verb runs.</remarks>
procedure UseHintManifest(const APath: string);

/// <summary>The names of the manifest sections that write a database.</summary>
/// <param name="ADbPath">The database, in any spelling.</param>
/// <returns>Names in manifest order; nil with no manifest or no such section.</returns>
function SectionsWritingDb(const ADbPath: string): TArray<string>;

/// <summary>The project files a project index may have been built from, the likeliest first: for the
/// .dpr / .dpk it holds (the one its project_tag names) the .dproj beside it, then the file itself; else a
/// .dproj of that name in the folder of an indexed file; else the project at the database's proper place.</summary>
/// <param name="AStore">The open index.</param>
/// <param name="ADbPath">Its path.</param>
/// <returns>Existing files only; nil when none is on disk.</returns>
function ProjectFilesOfStore(const AStore: ISymbolStore; const ADbPath: string): TArray<string>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  DRagLint.Core.Encoding,
  DRagLint.Core.Model,
  DRagLint.Core.Versions,  // dl:unit DRagLint.Core.Versions accepted -- the name of the mark belongs to the versions unit; this unit only asks whether it is there
  DRagLint.Project.Coherence,
  DRagLint.Index.Manifest,
  DRagLint.Refactor.MultiProjectRename,
  DRagLint.Storage.SQLite;

const
  { the DB meta key and value that Common.SCAN_TYPE_KEY / _PROJECT name; not taken from there: no cycle }
  RENEW_SCAN_KEY     = 'scan_type';
  RENEW_SCAN_PROJECT = 'project';

  { the parts of TIndexBuildOptions.AsMark }
  MARK_EXT      = 'ext';
  MARK_PLATFORM = 'platform';
  MARK_CONFIG   = 'config';
  MARK_TARGET   = 'target';
  MARK_RAW      = 'pp=0';
  EXT_DPROJ     = '.dproj';

var
  GHintManifest: string = ''; { full path of the --config file, or '' }

function TIndexBuildOptions.AsMark: string;
begin
  var Parts: TArray<string>:= nil;
  if ProjectExt <> '' then Parts:= Parts + [MARK_EXT + '=' + LowerCase(ProjectExt)];
  if Platform <> '' then Parts:= Parts + [MARK_PLATFORM + '=' + Platform];
  if Config <> '' then Parts:= Parts + [MARK_CONFIG + '=' + Config];
  if TargetCompiler <> '' then Parts:= Parts + [MARK_TARGET + '=' + TargetCompiler];
  if NoPreprocess then Parts:= Parts + [MARK_RAW];
  Result:= string.Join(';', Parts);
end;

function TIndexBuildOptions.AsArgs: string;
begin
  Result:= '';
  if Platform <> '' then Result:= Result + ' --platform "' + Platform + '"';
  if Config <> '' then Result:= Result + ' --build-config "' + Config + '"';
  if TargetCompiler <> '' then Result:= Result + ' --target-compiler "' + TargetCompiler + '"';
  if NoPreprocess then Result:= Result + ' --no-preprocess';
end;

{ '' when the value could end its quotes or is no text of one line. }
function PlainWord(const pValue: string): string;
begin
  Result:= pValue;
  for var C: Char in pValue do
    if (C < ' ') or CharInSet(C, ['"', '\', '%']) then Exit('');
end;

class function TIndexBuildOptions.OfMark(const pMark: string): TIndexBuildOptions;
begin
  Result:= Default(TIndexBuildOptions);
  for var Part: string in pMark.Split([';']) do
  begin
    var Cut: Integer:= Part.IndexOf('=');
    if Cut < 1 then Continue;
    var Key: string:= Part.Substring(0, Cut);
    var Value: string:= PlainWord(Part.Substring(Cut + 1));
    if Key = MARK_EXT then Result.ProjectExt:= Value
    else if Key = MARK_PLATFORM then Result.Platform:= Value
    else if Key = MARK_CONFIG then Result.Config:= Value
    else if Key = MARK_TARGET then Result.TargetCompiler:= Value
    else if Part = MARK_RAW then Result.NoPreprocess:= True;
  end;
end;

{ The libraries of external_stores: what the last index run with a library resolved the calls with. }
function StoredLibraries(const pStore: ISymbolStore): TArray<string>;
begin
  Result:= nil;
  if (pStore = nil) or (pStore.GetMetaValue(LIBRARY_RESOLVE_STATE_META_KEY) <> '') then Exit;
  var Json: TJSONValue:= TJSONObject.ParseJSONValue(pStore.GetMetaValue(EXTERNAL_STORES_META_KEY));
  try
    if Json is not TJSONArray then Exit;
    for var Item: TJSONValue in TJSONArray(Json) do
    begin
      var Path: string:= Item.GetValue<string>('path', '');
      if (Path <> '') and not Path.Contains('"') then Result:= Result + [Path];
    end;
  finally
    Json.Free;
  end;
end;

function StoredBuildArgs(const pStore: ISymbolStore; pWithLibraries: Boolean): string;
begin
  Result:= '';
  if pStore = nil then Exit;
  var Parts: TArray<string>:= [TIndexBuildOptions.OfMark(pStore.GetMetaValue(INDEX_BUILD_META_KEY)).AsArgs];
  if pWithLibraries then
    for var Path: string in StoredLibraries(pStore) do
      if TFile.Exists(Path) then Parts:= Parts + [' --library-db "' + Path + '"'];
  Result:= string.Join('', Parts);
end;

function LibraryGone(const pStore: ISymbolStore): string;
begin
  Result:= '';
  for var Path: string in StoredLibraries(pStore) do
    if not TFile.Exists(Path) then
      Exit(Format('its library %s does not exist any more; name another one with --library-db', [Path]));
end;

function ReadableIndex(const pDb: string): ISymbolStore;
begin
  var Why: string;
  Result:= if TFile.Exists(pDb) then TSQLiteSymbolStore.OpenReadable(pDb, Why) else nil;
end;

function LibraryGoneOfDb(const pDb: string): string;
begin
  Result:= LibraryGone(ReadableIndex(pDb));
end;

function BuildArgsOfDb(const pDb: string; pWithLibraries: Boolean): string;
begin
  Result:= StoredBuildArgs(ReadableIndex(pDb), pWithLibraries);
end;

function BuildOptionsOfDb(const pDb: string): TIndexBuildOptions;
begin
  Result:= Default(TIndexBuildOptions);
  var Store: ISymbolStore:= ReadableIndex(pDb);
  if Store <> nil then Result:= TIndexBuildOptions.OfMark(Store.GetMetaValue(INDEX_BUILD_META_KEY));
end;

function BuiltFromProject(const pStore: ISymbolStore; const pSource: string): string;
begin
  Result:= pSource;
  if pSource = '' then Exit;
  var Ext: string:= TIndexBuildOptions.OfMark(pStore.GetMetaValue(INDEX_BUILD_META_KEY)).ProjectExt;
  var Built: string:= ChangeFileExt(pSource, if Ext = '' then EXT_DPROJ else Ext);
  if TFile.Exists(Built) then Result:= Built;
end;

procedure UseHintManifest(const APath: string);
begin
  GHintManifest:= if (APath <> '') and TFile.Exists(APath) then TPath.GetFullPath(APath) else '';
end;

function SectionsWritingDb(const ADbPath: string): TArray<string>;
begin
  Result:= nil;
  if ADbPath = '' then Exit;
  try
    var Manifest: TIndexManifest:= if GHintManifest <> '' then TManifestIO.ParseText(TSourceFile.ReadSettings(GHintManifest), ExtractFilePath(GHintManifest))
      else TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
    for var Sec: TIndexSection in Manifest.Sections do
      if SameFileName(ExpandFileName(ExpandSectionDb(Manifest, Sec)), ExpandFileName(ADbPath)) then Result:= Result + [Sec.Name];
  except
    on E: Exception do Result:= nil; // a hint must not fail the verb; the run that needs the manifest reports it
  end;
end;

function ProjectFilesOfStore(const AStore: ISymbolStore; const ADbPath: string): TArray<string>;
begin
  Result:= nil;
  var Tag: string:= Trim(AStore.GetMetaValue(PROJECT_TAG_KEY));
  for var FS: TFileStamp in AStore.GetAllFileStamps do
    if MatchText(ExtractFileExt(FS.Path), ['.dproj', '.dpr', '.dpk']) and
       ((Tag = '') or SameText(Tag, SanitizeProjectTag(TPath.GetFileNameWithoutExtension(FS.Path)))) then
      for var Candidate: string in [ChangeFileExt(FS.Path, '.dproj'), FS.Path] do
        if TFile.Exists(Candidate) and not MatchText(Candidate, Result) then Result:= Result + [Candidate];
  if (Length(Result) = 0) and (Tag <> '') then
  begin
    var Folders: TArray<string>:= nil;
    for var FS: TFileStamp in AStore.GetAllFileStamps do
      if not MatchText(ExtractFileDir(FS.Path), Folders) then Folders:= Folders + [ExtractFileDir(FS.Path)];
    for var Folder: string in Folders do
      if TDirectory.Exists(Folder) then
        for var Candidate: string in TDirectory.GetFiles(Folder, '*.dproj') do
          if SameText(Tag, SanitizeProjectTag(TPath.GetFileNameWithoutExtension(Candidate))) then Result:= Result + [Candidate];
  end;
  if (Length(Result) = 0) and (ProjectOfDb(ADbPath) <> '') then Result:= [ProjectOfDb(ADbPath)];
end;

function RenewIndexArgs(const ADbPath: string; const AStore: ISymbolStore; const AOptions: string;
  const AProject: string): string;
begin
  var Config: string:= if GHintManifest <> '' then ' --config "' + GHintManifest + '"' else '';
  var Sections: TArray<string>:= SectionsWritingDb(ADbPath);
  if Length(Sections) > 0 then Exit('index --all --only ' + string.Join(',', Sections) + AOptions + Config);
  var ScanType: string:= if AStore <> nil then AStore.GetMetaValue(RENEW_SCAN_KEY) else '';
  if (ScanType <> '') and not SameText(ScanType, RENEW_SCAN_PROJECT) then Exit(Format('index <dir> --db "%s"%s%s', [ADbPath, AOptions, Config]));
  var Project: string:= '';
  if (AProject <> '') and TFile.Exists(AProject) then Project:= ExpandFileName(AProject)
  else if AStore <> nil then
  begin
    var Found: TArray<string>:= ProjectFilesOfStore(AStore, ADbPath);
    if Length(Found) > 0 then Project:= Found[0];
  end
  else if ADbPath <> '' then Project:= ProjectOfDb(ADbPath);
  var Target: string:= if Project <> '' then '"' + Project + '"' else '<file.dproj|.dpr|.dpk>';
  Result:= Format('index --project %s --db "%s"%s%s%s', [Target, ADbPath, StoredBuildArgs(AStore), AOptions, Config]);
end;

function StaleIndexNote(const AReport: TFreshnessReport; const AStore: ISymbolStore; const ADbPath: string): string;
begin
  Result:= '';
  if AReport.Verdict <> fvStale then Exit;
  var IsProject: Boolean:= SameText(AStore.GetMetaValue(RENEW_SCAN_KEY), RENEW_SCAN_PROJECT);
  { a folder or library index no section writes keeps the older, broader wording }
  if (not IsProject) and (Length(SectionsWritingDb(ADbPath)) = 0) then Exit(FreshnessNote(AReport, ADbPath));
  var Extra: string:= if Length(AReport.Examples) > 0 then ' e.g. ' + TPath.GetFileName(AReport.Examples[0]) else '';
  var Kind: string:= if IsProject then 'this is a PROJECT index, so refresh it with' else 'refresh with';
  Result:= Format('drag-lint: note: %d of %d indexed file(s) changed since this index was built%s. Answers may be stale -- %s: drag-lint %s',
    [AReport.Changed, AReport.Checked, Extra, Kind, RenewIndexArgs(ADbPath, AStore)]);
end;

end.
