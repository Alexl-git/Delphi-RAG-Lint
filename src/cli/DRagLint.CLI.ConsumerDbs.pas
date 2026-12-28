unit DRagLint.CLI.ConsumerDbs;

// ---------------------------------------------------------------------------
// Which databases a consumer verb reads (lane v1511 SPLIT, T07): the explicit --db list, else the manifest
// selection for the run's platform (CLI flag > the project's own folder > cwd > manifest default), with the
// first-use auto-create of a missing project index. Moved verbatim out of DRagLint.CLI.
// ---------------------------------------------------------------------------

interface

uses
  DRagLint.Index.Manifest, DRagLint.CLI.Common;

/// <summary>Reads the default platform from the first .dproj found under the
/// manifest section that covers ACwd. Returns '' if not found.</summary>
/// <param name="AManifest">Parsed manifest providing section include paths.</param>
/// <param name="ACwd">Current working directory; used for longest-prefix match.</param>
/// <returns>'Win32', 'Win64', or '' when no .dproj or Platform element is found.</returns>
/// <remarks>
/// Performs a top-directory-first search, then recursive if none found
/// at the top level. Not thread-safe; call from the main thread only.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.ConsumerDbs.ReadPlatformFor (DRagLint.CLI.ConsumerDbs.pas), DRagLint.CLI.LintRun.LoadManifestNameToDb (DRagLint.CLI.LintRun.pas), DRagLint.CLI.OtherVerbs.DoResolveDbsList (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.OtherVerbs.ResolveReadDbsForFileWith (DRagLint.CLI.OtherVerbs.pas)</para>
/// <para>Calls: DRagLint.CLI.ConsumerDbs.IsLibrarySection, DRagLint.CLI.ConsumerDbs.PlatformFromDprojFile, System.SysUtils.IncludeTrailingPathDelimiter, System.SysUtils.TStringHelper.StartsWith/1, System.SysUtils.TStringHelper.ToLower/0</para>
/// <para>Returns: ''; PlatformFromDprojFile(DprojFile)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.ConsumerDbs.IsLibrarySection"/>
/// <seealso cref="DRagLint.CLI.ConsumerDbs.PlatformFromDprojFile"/>
/// <seealso cref="System.SysUtils.IncludeTrailingPathDelimiter"/>
/// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
/// <seealso cref="System.SysUtils.TStringHelper.ToLower"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DetectPlatformFromDproj(const AManifest: TIndexManifest; const ACwd: string): string;

/// <summary>Reads the active platform of ONE .dproj: its <c>&lt;Platform Condition=...&gt;</c> element.</summary>
/// <param name="ADproj">Path of the .dproj; an unreadable or platform-less file yields ''.</param>
/// <returns>'Win32', 'Win64', or '' when the file names neither.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.ConsumerDbs.DetectPlatformFromDproj (DRagLint.CLI.ConsumerDbs.pas), DRagLint.CLI.IndexRun.SectionLibraryPlatform (DRagLint.CLI.IndexRun.pas)</para>
/// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadAllText/1, Pos, System.SysUtils.TStringHelper.Substring/2, System.SysUtils.TStringHelper.ToLower/0, System.SysUtils.TStringHelper.Trim/0</para>
/// <para>Returns: ''; Xml.Substring(P1, P2 - P1 - 1).Trim</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllText"/>
/// <seealso cref="System.SysUtils.TStringHelper.Substring"/>
/// <seealso cref="System.SysUtils.TStringHelper.ToLower"/>
/// <seealso cref="System.SysUtils.TStringHelper.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlatformFromDprojFile(const ADproj: string): string;

/// <summary>Loads the manifest a --project run reads: the walk starts at the project's
/// folder, falling back to the current directory when that manifest has no owner for the
/// project (so a cwd-only registration keeps working).</summary>
/// <param name="AEngineDir">The engine exe folder (the engine-level manifest location).</param>
/// <param name="AProjectPath">The --project argument, or ''.</param>
/// <returns>The loaded manifest; never nil-like, an empty manifest when none is found.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.ConsumerDbs.LibrariesOfRun (DRagLint.CLI.ConsumerDbs.pas), DRagLint.CLI.ConsumerDbs.ManifestNoteDbs (DRagLint.CLI.ConsumerDbs.pas), DRagLint.CLI.ConsumerDbs.MissingLibraryHint (DRagLint.CLI.ConsumerDbs.pas), DRagLint.CLI.ConsumerDbs.ResolveConsumerDbs (DRagLint.CLI.ConsumerDbs.pas), DRagLint.CLI.OtherVerbs.ResolveCompileCheckDb (DRagLint.CLI.OtherVerbs.pas) (+6 more)</para>
/// <para>Calls: DRagLint.CLI.Common.ResolveOwnProjectDb, DRagLint.CLI.ConsumerDbs.ManifestStartDir, DRagLint.Index.Manifest.TManifestIO.Load, System.SysUtils.GetCurrentDir</para>
/// <para>Returns: TManifestIO.Load(AEngineDir, ManifestStartDir(AProjectPath)); TManifestIO.Load(AEngineDir, GetCurrentDir)</para>
/// <seealso cref="DRagLint.CLI.Common.ResolveOwnProjectDb"/>
/// <seealso cref="DRagLint.CLI.ConsumerDbs.ManifestStartDir"/>
/// <seealso cref="DRagLint.Index.Manifest.TManifestIO.Load"/>
/// <seealso cref="System.SysUtils.GetCurrentDir"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LoadManifestForProject(const AEngineDir, AProjectPath: string): TIndexManifest;

/// <summary>The platform a read command works in: --platform, else the platform of the
/// --project folder, else of the current directory, else the manifest's default.</summary>
/// <param name="AManifest">The loaded manifest.</param>
/// <param name="ACheckPlatform">--platform, or ''.</param>
/// <param name="AProjectPath">--project, or ''.</param>
/// <returns>The platform name; '' only when the manifest names no default either.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.ConsumerDbs.ManifestNoteDbs (DRagLint.CLI.ConsumerDbs.pas), DRagLint.CLI.ConsumerDbs.MissingLibraryHint (DRagLint.CLI.ConsumerDbs.pas), DRagLint.CLI.ConsumerDbs.ResolveConsumerDbs (DRagLint.CLI.ConsumerDbs.pas), DRagLint.CLI.Support.ResolveLibraryDbs (DRagLint.CLI.Support.pas)</para>
/// <para>Calls: DRagLint.CLI.ConsumerDbs.DetectPlatformFromDproj, System.SysUtils.ExtractFilePath, System.SysUtils.GetCurrentDir</para>
/// <para>Returns: ACheckPlatform; DetectPlatformFromDproj(AManifest, ExtractFilePath(TPath.GetFullPath(AProjectPath))); ''; DetectPlatformFromDproj(AManifest, GetCurrentDir); AManifest.Settings.DefaultPlatform</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.ConsumerDbs.DetectPlatformFromDproj"/>
/// <seealso cref="System.SysUtils.ExtractFilePath"/>
/// <seealso cref="System.SysUtils.GetCurrentDir"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReadPlatformFor(const AManifest: TIndexManifest; const ACheckPlatform, AProjectPath: string): string;

/// <summary>Builds the missing project index AProjDb of AArgs.ProjectPath once, under a create lock (first use); never in lsp / serve or with --no-create.</summary>
/// <param name="AArgs">The run's arguments (ProjectPath, NoCreate, Command).</param>
/// <param name="AProjDb">The project index the manifest names.</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.ConsumerDbs.ResolveConsumerDbs (DRagLint.CLI.ConsumerDbs.pas), DRagLint.CLI.QueryVerbs.UsagesDbForFile (DRagLint.CLI.QueryVerbs.pas)</para>
/// <para>Calls: DRagLint.CLI.Common.ReindexOwnerProject, DRagLint.CLI.ConsumerDbs.EngineIsDeployedForCreate, DRagLint.CLI.ConsumerDbs.NoteOnce, DRagLint.CLI.ConsumerDbs.TryAcquireCreateLock, DRagLint.CLI.RenewHint.RenewIndexArgs, Flush, System.SysUtils.ExpandFileName, System.SysUtils.Format/2, Writeln</para>
/// <para>Complexity: 13 (cyclomatic, outer body), 29 lines (full implementation)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.Common.ReindexOwnerProject"/>
/// <seealso cref="DRagLint.CLI.ConsumerDbs.EngineIsDeployedForCreate"/>
/// <seealso cref="DRagLint.CLI.ConsumerDbs.NoteOnce"/>
/// <seealso cref="DRagLint.CLI.ConsumerDbs.TryAcquireCreateLock"/>
/// <seealso cref="DRagLint.CLI.RenewHint.RenewIndexArgs"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure AutoCreateMissingProjectDb(const AArgs: TArgs; const AProjDb: string);

/// <summary>The databases a consumer verb reads: the explicit --db list unchanged, else the manifest selection for the run's platform and project.</summary>
/// <param name="AArgs">The run's arguments.</param>
/// <returns>The databases, in reading order.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CallGraph.DoButterfly (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.CallGraph.DoReverseCallTree (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.ComponentReport.FindIndexes (DRagLint.CLI.ComponentReport.pas), DRagLint.CLI.Convert.DoConvertReemit (DRagLint.CLI.Convert.pas), DRagLint.CLI.Convert.DoConvertScaffold (DRagLint.CLI.Convert.pas) (+30 more)</para>
/// <para>Calls: DRagLint.CLI.Common.IsLibrarySectionDb, DRagLint.CLI.Common.LibrarySectionDbs, DRagLint.CLI.Common.ResolveOwnProjectDb, DRagLint.CLI.ConsumerDbs.AutoCreateMissingProjectDb, DRagLint.CLI.ConsumerDbs.ChooseLibrarySections, DRagLint.CLI.ConsumerDbs.LoadManifestForProject, DRagLint.CLI.ConsumerDbs.NoteOnce, DRagLint.CLI.ConsumerDbs.ReadPlatformFor, DRagLint.Index.DbSelect.TDbSelect.Resolve, DRagLint.Index.Manifest.OrderDbsByMembership (+8 more)</para>
/// <para>Complexity: 15 (cyclomatic, outer body), 136 lines (full implementation)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.Common.IsLibrarySectionDb"/>
/// <seealso cref="DRagLint.CLI.Common.LibrarySectionDbs"/>
/// <seealso cref="DRagLint.CLI.Common.ResolveOwnProjectDb"/>
/// <seealso cref="DRagLint.CLI.ConsumerDbs.AutoCreateMissingProjectDb"/>
/// <seealso cref="DRagLint.CLI.ConsumerDbs.ChooseLibrarySections"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ResolveConsumerDbs(const AArgs: TArgs): TArray<string>;

/// <summary>Forgets the once-per-run notes of ResolveConsumerDbs / AutoCreateMissingProjectDb
/// (`no index owns`, the manifest claim, the auto-create line).</summary>
/// <remarks>
/// 1.66 INPROC: the notes are once per RUN; a CLI process ends with its run, an in-process host (DLTester, the IDE / MCP hosts) does not, so DRagLint.CLI.Run calls this after every command. Not thread-safe: one Run at a time.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunAndCleanUp (DRagLint.CLI.pas)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ResetConsumerNotes;
/// <summary>1.67 COND-DOC: the databases whose PROJECT NOTES a hover may show beside the answer --
/// the manifest's whole selection for the run's platform, which a --project run narrowed out of
/// ResolveConsumerDbs (owner question 5: notes yes, answer no).</summary>
/// <param name="AArgs">The run's arguments.</param>
/// <returns>Empty with an explicit --db (the caller's list is the whole session) or without
/// --project (ResolveConsumerDbs already holds every manifest database); else the manifest
/// selection in reading order. Never builds an index; a manifest that does not load gives empty.</returns>
function ManifestNoteDbs(const AArgs: TArgs): TArray<string>;

/// <summary>The project source a project file of Delphi 2005 to 2007 stands for.</summary>
/// <param name="pPath">The value of --project.</param>
/// <returns>For an existing .bdsproj its main source, else the .dpr or .dpk of the same name beside it; otherwise pPath unchanged.</returns>
function ProjectFileOf(const pPath: string): string;

/// <summary>Leaves the library sections of the manifest that are for the project of this run, and corrects a platform that is only
/// the default of the configuration.</summary>
/// <param name="pManifest">Changed: with a section whose "targetCompiler" is the Delphi of the run only that one stays, else the ones
/// without the key. A project older than Delphi XE2 gets no library of Delphi XE2 or later. Sections of projects stay.</param>
/// <param name="pArgs">The run: --platform, --target-compiler, --project, --db.</param>
/// <param name="pPlatform">In: the platform of ReadPlatformFor. Out: the only platform the library sections offer, when --platform was not
/// given and the project is older than Delphi XE2 or has no .dproj that names a platform.</param>
/// <remarks>Opens the project index read-only, for the options it was built with, when the configuration names a library. A library that is
/// too new for the project is named on stderr, once per run.</remarks>
procedure ChooseLibrarySections(var pManifest: TIndexManifest; const pArgs: TArgs; var pPlatform: string);

/// <summary>Why no library section served this run, and what to write into which file.</summary>
/// <param name="pArgs">The run that found no library.</param>
/// <returns>One sentence with the path of drag-lint.json; '' when the configuration cannot be read.</returns>
function MissingLibraryHint(const pArgs: TArgs): string;

/// <summary>The libraries this run can read, whatever the names of their files are.</summary>
/// <param name="pArgs">The run: --library-db, --project.</param>
/// <returns>The ones of --library-db and of the library sections of drag-lint.json, for every platform; for PlaceOfDb.</returns>
function LibrariesOfRun(const pArgs: TArgs): TArray<string>;

implementation

uses
  DRagLint.CLI.LibraryReady,
  DRagLint.CLI.RenewHint,
  DRagLint.Core.Interfaces,
  DRagLint.Lint.TargetCompiler,  // dl:unit DRagLint.Lint.TargetCompiler accepted -- default_target_compiler belongs to the interface of that unit; this unit only compares with it: "nothing was named"
  System.StrUtils,
  DRagLint.Core.DirWalk,
  DRagLint.Core.Encoding, { TSourceFile }
  System.SysUtils, System.Generics.Collections, Winapi.Windows, System.Classes, System.IOUtils,
  System.DateUtils, System.SyncObjs, System.Math, System.Character, FireDAC.Stan.Async,
  FireDAC.DApt, DRagLint.Storage.FileMembership, DRagLint.Project.Resolver, DRagLint.Index.DbSelect;

const
  FIRST_WIN64_COMPILER = 23; { XE2: every Delphi before it makes Win32 programs only }
  OLD_PLATFORM = 'Win32';
  PROJECT_INDEX_FOLDER = '_D-RAG';
  EXT_BDSPROJ = '.bdsproj';
  LIBRARY_SOURCE = 'registry-libraries'; { = LIBRARY_SECTION_SOURCE of CLI.Support, which uses this unit }
  PROJECT_SOURCES: array[0..1] of string = ('.dpr', '.dpk');
  UNIT_OF_NEW_DELPHI = 'System.SysUtils';
  ANY_OLD_DELPHI = '7'; { an example: which of the old ones it is, is not known }
  NEW_LIBRARY_NOTE = 'drag-lint: note: the library %s is of Delphi XE2 or later and this project is of %s: it is not used, and nothing is ' +
    'said about names that are not in the project. For a library of your own Delphi: drag-lint index <its Source folder> --db <file> --target-compiler <5, 7, 2007 ..>';

function NoteOnce(const AKey: string): Boolean; forward;

function ProjectFileOf(const pPath: string): string;
const
  MAIN_SOURCE = '<Source Name="MainSource">';
begin
  Result:= pPath;
  if not SameText(ExtractFileExt(pPath), EXT_BDSPROJ) or not TFile.Exists(pPath) then Exit;
  var Found: string:= '';
  var Xml: string:= TSourceFile.ReadAllText(pPath);
  var At: Integer:= Pos(MAIN_SOURCE, Xml);
  if At > 0 then
  begin
    Inc(At, Length(MAIN_SOURCE));
    Found:= TPath.Combine(ExtractFilePath(pPath), Trim(Copy(Xml, At, Pos('<', Xml, At) - At)));
  end;
  for var Ext: string in PROJECT_SOURCES do
    if not TFile.Exists(Found) then Found:= ChangeFileExt(pPath, Ext);
  if TFile.Exists(Found) then Result:= Found;
end;

function IsLibrarySection(const pSection: TIndexSection): Boolean;
begin
  Result:= SameText(pSection.Source, LIBRARY_SOURCE);
end;

{ The index of the project of this run: the one named, else the project's own. }
function IndexOfRun(const pManifest: TIndexManifest; const pArgs: TArgs): string;
begin
  Result:= '';
  if Length(pArgs.DbPaths) > 0 then Exit(pArgs.DbPaths[0]);
  if pArgs.ProjectPath = '' then Exit;
  var Claimants: TArray<string>;
  if ResolveOwnProjectDb(pManifest, pArgs.ProjectPath, Result, Claimants) = pdmAmbiguous then Result:= '';
end;

{ CompilerVersion of the run: --target-compiler, else what the index was built with, else the lint configuration; 0 = not known. }
function CompilerOfRun(const pArgs: TArgs; const pMark: TIndexBuildOptions): Integer;
begin
  var Why: string;
  if ParseCompilerToken(pArgs.TargetCompiler, Result, Why) or ParseCompilerToken(pMark.TargetCompiler, Result, Why) then Exit;
  Result:= ActiveTargetCompiler;
  if Result = DEFAULT_TARGET_COMPILER then Result:= 0;
end;

{ The project file of the run; '' when it is not known. An index in <project folder>\_D-RAG tells its project by its place. }
function ProjectFileOfRun(const pArgs: TArgs; const pDb: string): string;
begin
  Result:= pArgs.ProjectPath;
  if (Result <> '') or (pDb = '') then Exit;
  var Folder: string:= ExcludeTrailingPathDelimiter(ExtractFilePath(ExpandFileName(pDb)));
  if not SameText(ExtractFileName(Folder), PROJECT_INDEX_FOLDER) then Exit;
  for var Ext: string in PROJECT_SOURCES do
  begin
    Result:= TPath.Combine(ExtractFilePath(Folder), ChangeFileExt(ExtractFileName(pDb), Ext));
    if TFile.Exists(Result) then Exit;
  end;
  Result:= '';
end;

{ Older than Delphi XE2: so it was said, or the project has the files only Delphi 1 to 2007 write and no .dproj. }
function IsOldProject(const pProject: string; pCompiler: Integer): Boolean;
begin
  Result:= (pCompiler > 0) and (pCompiler < FIRST_WIN64_COMPILER);
  if (pCompiler > 0) or (pProject = '') or TFile.Exists(ChangeFileExt(pProject, '.dproj')) then Exit;
  for var Ext: string in ['.dof', EXT_BDSPROJ] do
    if TFile.Exists(ChangeFileExt(pProject, Ext)) then Result:= True;
end;

{ The index of a library section for one platform. }
function LibraryFileOf(const pManifest: TIndexManifest; const pSection: TIndexSection; const pPlatform: string): string;
begin
  var Lib: TIndexSection:= pSection;
  if Lib.Db = '' then Lib.Db:= pSection.Name + '-{platform}.sqlite';
  Result:= StringReplace(ExpandSectionDb(pManifest, Lib), '{platform}', pPlatform, [rfReplaceAll, rfIgnoreCase]);
end;

{ The first index of the section that is of Delphi XE2 or later: so it was built (--target-compiler), or it holds the unit System.SysUtils,
  a name no Delphi before XE2 has. '' for an older library and for one that cannot be read. }
function NewLibraryOf(const pManifest: TIndexManifest; const pSection: TIndexSection): string;
begin
  for var Platform: string in pSection.Platforms do
  begin
    Result:= LibraryFileOf(pManifest, pSection, Platform);
    var Store: ISymbolStore:= ReadableIndex(Result);
    if Store = nil then Continue;
    var Version: Integer;
    var Why: string;
    if ParseCompilerToken(TIndexBuildOptions.OfMark(Store.GetMetaValue(INDEX_BUILD_META_KEY)).TargetCompiler, Version, Why) then
    begin
      if Version >= FIRST_WIN64_COMPILER then Exit;
    end
    else if Length(Store.FindSymbolsByQualifiedName(UNIT_OF_NEW_DELPHI)) > 0 then Exit;
  end;
  Result:= '';
end;

{ Takes the libraries out that are too new for an old project, and says so. }
procedure DropNewLibraries(var pManifest: TIndexManifest; pCompiler: Integer);
begin
  var Kept: TArray<TIndexSection>:= nil;
  for var Section: TIndexSection in pManifest.Sections do
  begin
    var Lib: string:= if IsLibrarySection(Section) then NewLibraryOf(pManifest, Section) else '';
    if Lib = '' then Kept:= Kept + [Section]
    else if NoteOnce('newlibrary|' + Lib) then
      Writeln(ErrOutput, Format(NEW_LIBRARY_NOTE, [Lib, (if pCompiler > 0 then CompilerDisplayName(pCompiler) else 'a Delphi before XE2')]));
  end;
  pManifest.Sections:= Kept;
end;

function LibrariesOfRun(const pArgs: TArgs): TArray<string>;
begin
  Result:= if NamesLibrary(pArgs.LibraryDbs) then pArgs.LibraryDbs else nil;
  try
    Result:= Result + LibrarySectionDbs(LoadManifestForProject(ExtractFilePath(ParamStr(0)), pArgs.ProjectPath));
  except  // dl:ok try-except-swallowed@2bb3 -- REVIEWED 2026-12-28 TAILS311: only the word behind place= needs it; a drag-lint.json that does not load must not end a query whose indexes are named with --db
    on E: Exception do Exit; { without --db the lookup of the indexes has reported it }
  end;
end;

{ The project has no .dproj that names its platform, so the platform of the run is only the default of the configuration.
  Of an index that is not in <project folder>\_D-RAG only the stored options tell. }
function PlatformIsDefault(const pArgs: TArgs; const pDb: string; const pMark: TIndexBuildOptions): Boolean;
begin
  var Project: string:= pArgs.ProjectPath;
  if Project = '' then
  begin
    var Folder: string:= ExcludeTrailingPathDelimiter(ExtractFilePath(ExpandFileName(pDb)));
    if SameText(ExtractFileName(Folder), PROJECT_INDEX_FOLDER) then
      Project:= TPath.Combine(ExtractFilePath(Folder), ChangeFileExt(ExtractFileName(pDb), PROJECT_SOURCES[0]));
    if not TFile.Exists(Project) then Project:= ChangeFileExt(Project, PROJECT_SOURCES[1]);
    if (Project = '') or not TFile.Exists(Project) then
      Exit(MatchText(pMark.ProjectExt, PROJECT_SOURCES));
  end;
  Result:= PlatformOfDproj(ChangeFileExt(Project, '.dproj')) = '';
end;

{ The platforms the library sections offer, each once; '*' stays as it is. }
function OfferedPlatforms(const pManifest: TIndexManifest): TArray<string>;
begin
  Result:= nil;
  for var Section: TIndexSection in pManifest.Sections do
    if IsLibrarySection(Section) then
      for var Name: string in Section.Platforms do
        if not MatchText(Name, Result) then Result:= Result + [Name];
end;

procedure ChooseLibrarySections(var pManifest: TIndexManifest; const pArgs: TArgs; var pPlatform: string);
begin
  var Targeted: Boolean:= False;
  for var Section: TIndexSection in pManifest.Sections do
    Targeted:= Targeted or (IsLibrarySection(Section) and (Section.TargetCompiler <> ''));
  var Offered: TArray<string>:= OfferedPlatforms(pManifest);
  if Offered = nil then Exit; { no library that can be used }

  var Db: string:= IndexOfRun(pManifest, pArgs);
  var Mark: TIndexBuildOptions:= BuildOptionsOfDb(Db);
  var Compiler: Integer:= CompilerOfRun(pArgs, Mark);
  var IsOld: Boolean:= IsOldProject(ProjectFileOfRun(pArgs, Db), Compiler);
  if not Targeted and not IsOld and (MatchText(pPlatform, Offered) or MatchText('*', Offered)) then Exit;
  if Targeted then
  begin
    var Own, Others: TArray<TIndexSection>;
    var HasOwn: Boolean:= False;
    for var Section: TIndexSection in pManifest.Sections do
    begin
      var Version: Integer;
      var Why: string;
      var OfThis: Boolean:= IsLibrarySection(Section) and (Section.TargetCompiler <> '')
        and ParseCompilerToken(Section.TargetCompiler, Version, Why) and (Version = Compiler);
      HasOwn:= HasOwn or OfThis;
      if OfThis or not IsLibrarySection(Section) then Own:= Own + [Section];
      if not IsLibrarySection(Section) or (Section.TargetCompiler = '') then Others:= Others + [Section];
    end;
    pManifest.Sections:= if HasOwn then Own else Others;
    Targeted:= HasOwn;
  end;
  if IsOld and not Targeted then DropNewLibraries(pManifest, Compiler);
  Offered:= OfferedPlatforms(pManifest);
  if (pArgs.CheckPlatform <> '') or (Length(Offered) <> 1) or (Offered[0] = '*') or SameText(Offered[0], pPlatform) then Exit;
  if IsOld or PlatformIsDefault(pArgs, Db, Mark) then pPlatform:= Offered[0];
end;

function MissingLibraryHint(const pArgs: TArgs): string;
begin
  Result:= '';
  try
    var EngineDir: string:= ExtractFilePath(ParamStr(0));
    var Manifest: TIndexManifest:= LoadManifestForProject(EngineDir, pArgs.ProjectPath);
    var ConfigFile: string:= TInstalledLayout.ManifestLocation(EngineDir).Path;
    var Platform: string:= ReadPlatformFor(Manifest, pArgs.CheckPlatform, pArgs.ProjectPath);
    var Db: string:= IndexOfRun(Manifest, pArgs);
    var Mark: TIndexBuildOptions:= BuildOptionsOfDb(Db);
    var Compiler: Integer:= CompilerOfRun(pArgs, Mark);
    var IsOld: Boolean:= IsOldProject(ProjectFileOfRun(pArgs, Db), Compiler);
    ChooseLibrarySections(Manifest, pArgs, Platform);
    var Wanted: string:= if IsOld and (pArgs.CheckPlatform = '') then OLD_PLATFORM else Platform;
    for var Section: TIndexSection in Manifest.Sections do
    begin
      if not IsLibrarySection(Section) then Continue;
      if Section.Platforms = nil then
        Exit(Format('%s: section "%s" names no platform: add "platforms": ["%s"]', [ConfigFile, Section.Name, Wanted]));
      if not MatchText(Platform, Section.Platforms) and not MatchText('*', Section.Platforms) then
      begin
        Result:= Format('%s: section "%s" is for %s, this run is for %s', [ConfigFile, Section.Name, string.Join(', ', Section.Platforms), Platform]);
        Continue;
      end;
      Exit(Format('%s: section "%s" names %s, which does not exist', [ConfigFile, Section.Name, LibraryFileOf(Manifest, Section, Platform)]));
    end;
    if Result <> '' then Exit;
    { the token as it was typed; from the lint configuration only the number is known here }
    var Token: string:= if pArgs.TargetCompiler <> '' then pArgs.TargetCompiler else if Mark.TargetCompiler <> '' then Mark.TargetCompiler
      else if Compiler > 0 then IntToStr(Compiler) else if IsOld then ANY_OLD_DELPHI else '';
    var Target: string:= if IsOld then Format(' "targetCompiler": "%s",', [Token]) else '';
    Result:= Format('To name one for every run, add to "indexes": {"sections": [...]} of %s: ' +
      '{"name": "library%s", "source": "registry-libraries",%s "platforms": ["%s"], "db": "C:\\path\\lib.sqlite"}',
      [ConfigFile, (if IsOld then '-D' + Token else ''), Target, Wanted]);
  except
    on E: Exception do Result:= ''; { a manifest that does not load has been reported by the lookup itself; the hint is an addition }
  end;
end;

function DetectPlatformFromDproj(const AManifest: TIndexManifest; const ACwd: string): string;
var
  Sections  : TArray<TIndexSection>;
  Sec       : TIndexSection        ;
  IncPath   : string               ;
  BestLen   : Integer              ;
  BestInc   : string               ;
  CwdNorm   : string               ;
  IncNorm   : string               ;
  DprojFile : string               ;
  DprojFiles: TArray<string>       ;
begin
  Result:= '';
  CwdNorm:= IncludeTrailingPathDelimiter( TPath.GetFullPath(ACwd)).ToLower;
  BestLen:= -1;
  BestInc:= '';

  // Find manifest section whose include is the longest ancestor of ACwd.
  Sections:= AManifest.Sections;
  for Sec in Sections do
  begin
    if IsLibrarySection(Sec) then Continue;
    for IncPath in Sec.Include do
    begin
      IncNorm:= IncludeTrailingPathDelimiter( TPath.GetFullPath(IncPath)).ToLower;
      if CwdNorm.StartsWith(IncNorm) and (Length(IncNorm) > BestLen) then
      begin
        BestLen:= Length(IncNorm);
        BestInc:= IncPath;
      end;
    end;
  end;

  if BestInc = '' then Exit;

  // Find first .dproj under that include path (top dir first, then recursive).
  try
    DprojFiles:= TDirectory.GetFiles(BestInc, '*.dproj', TSearchOption.soTopDirectoryOnly);
    if Length(DprojFiles) = 0 then DprojFiles:= TDirectory.GetFiles(BestInc, '*.dproj', TSearchOption.soAllDirectories);
    if Length(DprojFiles) = 0 then Exit;
    DprojFile:= DprojFiles[0];
  except  // dl:ok bare-except@8f3b, try-except-swallowed@8f3b -- REVIEWED 2026-11-19 SLZ-MARK: deliberate: an unreadable dir, file or stamp becomes the empty result or an Exit; best-effort file operation, failure is harmless to the caller
    Exit;
  end;
  Result:= PlatformFromDprojFile(DprojFile);
end; // function DetectPlatformFromDproj

function PlatformFromDprojFile(const ADproj: string): string;
var
  Xml: string ;
  P1 : Integer;
  P2 : Integer;
begin
  Result:= '';
  // Parse <Platform Condition="'$(Platform)'==''">Win64</Platform>
  try
    Xml:= TSourceFile.ReadAllText(ADproj);
  except  // dl:ok try-except-swallowed@8f3b, bare-except@8f3b -- REVIEWED 2026-11-19 SLZ-MARK: best-effort probe or file read with a documented fallback; the handler assigns that fallback or exits, so no result is lost silently
    Exit;
  end;

  // Find <Platform Condition=...>Win64</Platform> ? search for the opening tag
  // directly so we are not confused by attribute quote style.
  P1:= Pos('<Platform Condition=', Xml);
  if P1 = 0 then P1:= Pos('<platform condition=', Xml.ToLower);
  while P1 > 0 do
  begin
    P1:= Pos('>', Xml, P1);
    if P1 = 0 then Break;
    P2:= Pos('<', Xml, P1 + 1);
    if P2 = 0 then Break;
    Result:= Xml.Substring(P1, P2 - P1 - 1).Trim;
    if (Result = 'Win32') or (Result = 'Win64') then Exit;
    Result:= '';
    // Search again from after this element (handles multiple Platform elements).
    P1:= Pos('<Platform Condition=', Xml, P2);
    if P1 = 0 then Break;
  end;
end; // function PlatformFromDprojFile

// v0.45 Task 9: resolve the DB list for consumer commands (query/lsp/serve)
// when the user supplied no --db flags.
// Steps:
//   1. If the user gave --db flags, return those unchanged.
//   2. Otherwise load the manifest, pick platform, call TDbSelect.Resolve,
//      use that list.
//   3. If no manifest is found or the resolved list is empty, fall back to the
//      default .\drag-lint.sqlite so existing behaviour is preserved.
//   4. --project: the list is the project's OWN index (when it exists) plus the
//      platform library, nothing else (owner ruling 2026-08-13; 1.20.4).
/// <summary>Where the local-manifest walk starts for a run.</summary>
/// <param name="AProjectPath">The --project argument, or ''.</param>
/// <returns>The folder of an existing --project file, else the current directory.</returns>
function ManifestStartDir(const AProjectPath: string): string;
begin
  Result:= GetCurrentDir;
  if (AProjectPath <> '') and TFile.Exists(AProjectPath) then
    Result:= ExcludeTrailingPathDelimiter(ExtractFilePath(TPath.GetFullPath(AProjectPath)));
end;

function LoadManifestForProject(const AEngineDir, AProjectPath: string): TIndexManifest;
var
  NoClaimants: TArray<string>;
  NoDb       : string        ;
begin
  Result:= TManifestIO.Load(AEngineDir, ManifestStartDir(AProjectPath));
  if ((AProjectPath <> '') and (ManifestStartDir(AProjectPath) <> GetCurrentDir)) and (ResolveOwnProjectDb(Result, AProjectPath, NoDb, NoClaimants) = pdmNone) then Result:= TManifestIO.Load(AEngineDir, GetCurrentDir);
end;

var
  GNotedOnce: string = '';

{ True the FIRST time AKey is seen in this process, so a note printed per
  ResolveConsumerDbs call (lint-all calls it repeatedly) appears once. }
function NoteOnce(const AKey: string): Boolean;
begin
  Result:= not GNotedOnce.Contains('|' + LowerCase(AKey) + '|');
  if Result then GNotedOnce:= GNotedOnce + '|' + LowerCase(AKey) + '|';
end;

procedure ResetConsumerNotes;
begin
  GNotedOnce:= '';
end;

function ReadPlatformFor(const AManifest: TIndexManifest; const ACheckPlatform, AProjectPath: string): string;
begin
  Result:= ACheckPlatform;
  if Result <> '' then Exit;
  if AProjectPath <> '' then
    try
      Result:= DetectPlatformFromDproj(AManifest, ExtractFilePath(TPath.GetFullPath(AProjectPath)));
    except  // dl:ok bare-except@86a2 -- REVIEWED 2026-11-05 any failure on a bad --project path means "no platform from it"; the cwd and manifest fallbacks below still answer
      Result:= '';
    end;
  if Result = '' then Result:= DetectPlatformFromDproj(AManifest, GetCurrentDir);
  if Result = '' then Result:= AManifest.Settings.DefaultPlatform;
end;

{ C8 (owner override 2026-11-05): the project's own index is missing and the run names the
  project (--project). A verb that needs it builds it fresh at the project's proper path
  (the manifest owner, else <project dir>\_D-RAG\<base>.sqlite) and says so on ONE stderr
  line. NEVER when: --no-create; an explicit --db (ResolveConsumerDbs returned earlier);
  no project file; the servers (lsp, serve); a non-deployed engine (a private copy: not under third_party\dll-win64,
  Program Files or LocalAppData\Programs) or DRAGLINT_NO_AUTOCREATE=1. Two creators must not
  race: an exclusive <db>.creating lock; the loser creates nothing. resolve-dbs never calls this. }
function EngineIsDeployedForCreate: Boolean;
var
  Dir: string;
begin
  if GetEnvironmentVariable('DRAGLINT_NO_AUTOCREATE') = '1' then Exit(False);
  Dir:= LowerCase(ExtractFilePath(ParamStr(0)));
  Result:= Dir.Contains('\third_party\dll-win64\') or Dir.Contains('\program files')
    or Dir.Contains('\appdata\local\programs\');
end;

function TryAcquireCreateLock(const AProjDb, ALockPath: string): TFileStream;
begin
  try
    CreateFolderIfMissing(ExtractFilePath(ExpandFileName(AProjDb)));
    Result:= TFileStream.Create(ALockPath, fmCreate or fmShareExclusive);
  except
    on Exception do Result:= nil; { held by another creator, or the folder is not writable }
  end;
end;

procedure AutoCreateMissingProjectDb(const AArgs: TArgs; const AProjDb: string);
var
  Lock: TFileStream;
  LockPath: string;
begin
  { the servers are read-only: opening a file never builds an index }
  if AArgs.NoCreate or (AProjDb = '') or (AArgs.ProjectPath = '') or (AArgs.Command = 'lsp') or (AArgs.Command = 'serve') then Exit;
  if TFile.Exists(AProjDb) or (not TFile.Exists(AArgs.ProjectPath)) then Exit;
  if not EngineIsDeployedForCreate then Exit;
  if not NoteOnce('autocreate|' + ExpandFileName(AProjDb)) then Exit;
  LockPath:= AProjDb + '.creating';
  Lock:= TryAcquireCreateLock(AProjDb, LockPath);
  if Lock = nil then Exit; { another creator holds the lock (or the folder is not writable): create nothing }
  try
    Writeln(ErrOutput, Format('NOTE: the index of %s did not exist; building it now at %s (first use; pass --no-create to skip): drag-lint index --project "%s" --db "%s"',
      [AArgs.ProjectPath, AProjDb, AArgs.ProjectPath, AProjDb]));
    Flush(ErrOutput);
    { 148 IX: a build stopped after the parse wrote the file (the 10-minute child timeout on a large project)
      leaves a HALF index. Say so, or this run and every later one read it as complete.
      Guard: DLTester DLT.T4fs1.AutocreateProjectDb arm M. }
    if not ReindexOwnerProject(AArgs.ProjectPath, AProjDb, 'auto-create') then
      if TFile.Exists(AProjDb) then
        Writeln(ErrOutput, Format('NOTE: building it did not finish; %s is INCOMPLETE and answers short until ' +
          'this completes it: drag-lint %s', [AProjDb, RenewIndexArgs(AProjDb, nil, '', AArgs.ProjectPath)]))
      else Writeln(ErrOutput, 'NOTE: building it failed; the run continues without the project index.');
  finally
    Lock.Free;
    TFile.Delete(LockPath);
  end;
end;

function ManifestNoteDbs(const AArgs: TArgs): TArray<string>;
begin
  Result:= nil;
  if (Length(AArgs.DbPaths) > 0) or (AArgs.ProjectPath = '') then Exit;
  try
    var Manifest: TIndexManifest:= LoadManifestForProject(ExtractFilePath(ParamStr(0)), AArgs.ProjectPath);
    var Resolver: DRagLint.Project.Resolver.TProjectResolver:= DRagLint.Project.Resolver.TProjectResolver.Create;
    try
      var Platform: string:= ReadPlatformFor(Manifest, AArgs.CheckPlatform, AArgs.ProjectPath);
      ChooseLibrarySections(Manifest, AArgs, Platform);
      Result:= TDbSelect.Resolve(Manifest, Platform, Resolver, True);
    finally
      Resolver.Free;
    end;
  except
    { The answer's own ResolveConsumerDbs already reported a manifest that does not load (any
      parse / IO error, the same catch-all as there); the notes are an addition, so they stay empty. }
    on E: Exception do Result:= nil;
  end;
end; // function

function ResolveConsumerDbs(const AArgs: TArgs): TArray<string>;
var
  Manifest : TIndexManifest                            ;
  Resolver : DRagLint.Project.Resolver.TProjectResolver;
  EngineDir: string                                    ;
  Platform : string                                    ;
  Resolved : TArray<string>                            ;
  ProjDb   : string                                    ;
  Claimants: TArray<string>                            ;
  LibDbs   : TArray<string>                            ;
  D        : string                                    ;
begin
  // User supplied explicit --db: honour without modification.
  if Length(AArgs.DbPaths) > 0 then
  begin
    Result:= AArgs.DbPaths;
    Exit;
  end;

  ProjDb   := '';
  Claimants:= nil;
  LibDbs   := nil;
  // Try manifest-driven selection.
  try
    EngineDir:= ExtractFilePath(ParamStr(0));
    { 1.20.4 #4b-2: the local-manifest walk starts at the PROJECT's folder when --project
      names one (as index / refresh-findings do), so a read picks the same DB the write
      did. Conservative: when that manifest has no owner for the project, fall back to the
      old cwd walk, so a cwd-only registration keeps working. }
    Manifest:= LoadManifestForProject(EngineDir, AArgs.ProjectPath);

    { Pick platform: CLI --platform > the PROJECT'S OWN folder when --project
      names one > cwd detection > manifest defaultPlatform. Reading only the cwd
      is how `lint-all --project C:\Projects\YADF\YADF.dproj`, run from this
      repo, took its platform from a directory the project has nothing to do
      with -- and then resolved a foreign index to match. --project is a far
      stronger signal about which project is meant than where the shell
      happens to be standing. }
    Platform:= ReadPlatformFor(Manifest, AArgs.CheckPlatform, AArgs.ProjectPath);
    ChooseLibrarySections(Manifest, AArgs, Platform);

    Resolver:= DRagLint.Project.Resolver.TProjectResolver.Create;
    try
      Resolved:= TDbSelect.Resolve(Manifest, Platform, Resolver, True);
    finally
      Resolver.Free;
    end;

    { The one DB that owns --project: the manifest's exact owner (the same
      ResolveProjectDb the IDE's Rebuild Index and `resolve-dbs --project` use),
      else the project's own _D-RAG default. Two claimants name no owner: a
      guessed owner is worse than none. }
    if AArgs.ProjectPath <> '' then
    begin
      if ResolveOwnProjectDb(Manifest, AArgs.ProjectPath, ProjDb, Claimants) = pdmAmbiguous then ProjDb:= '';
      LibDbs:= LibrarySectionDbs(Manifest);
      AutoCreateMissingProjectDb(AArgs, ProjDb);
    end;
  except
    on E: Exception do
    begin
      // Any manifest parse / IO error: fall through to default -- and say so.
      Resolved:= nil;
      ProjDb  := '';
      LibDbs  := nil;
      Writeln(ErrOutput, Format('NOTE: could not load the manifest (%s: %s); falling back to the default database.',
                                [E.ClassName, E.Message]));
    end;
  end; // try

  if Length(Resolved) > 0 then Result:= Resolved
  else
  begin
    // Fallback: single default DB (preserves pre-Task-9 behaviour).
    Result:= [AArgs.DbPath];
  end;

  { --project: THE PROJECT'S OWN INDEX, THEN THE PLATFORM LIBRARY, AND NOTHING
    ELSE. Owner ruling 2026-08-13: the authoritative set is the platform library
    plus the project DB; every other database -- another project's above all --
    is noise and misleading, for reads as much as for writes.

    This list used to be the manifest's sections with the owner PROMOTED to the
    front and the siblings kept behind it. Consumers take Result[0] as their
    store (lint-all, wiring, exceptions-sync), so an owner-less project then
    opened whichever sibling was declared first; and multi-DB readers (query,
    hover) answered by NAME from every sibling even when the owner was in
    front. Library sections are recognised by section KIND (LibrarySectionDbs),
    not by a file-name prefix.

    With no index of its own (never built, or two sections claim it) only the
    library is left, and that is SAID: an empty answer must not read as a
    clean one. }
  if AArgs.ProjectPath <> '' then
  begin
    var Kept: TArray<string>:= nil;
    if (ProjDb <> '') and TFile.Exists(ProjDb) then Kept:= [ProjDb]
    else if Length(Claimants) > 1 then
    begin
      if NoteOnce('claim|' + ExpandFileName(AArgs.ProjectPath)) then
      Writeln(ErrOutput, Format('NOTE: %d manifest sections claim %s (%s) -- no index owns it, and other ' +
                                'projects'' indexes are not consulted. Fix the manifest or pass --db.',
                                [Length(Claimants), AArgs.ProjectPath, string.Join(', ', Claimants)]));
    end
    else if NoteOnce('noowner|' + ExpandFileName(AArgs.ProjectPath)) then
      Writeln(ErrOutput, Format('NOTE: no index owns %s -- other projects'' indexes are not consulted. ' +
                                'Build it: drag-lint index --project "%s"', [AArgs.ProjectPath, AArgs.ProjectPath]));
    for D in Result do
      if IsLibrarySectionDb(LibDbs, D) and not SameText(ExpandFileName(D), ExpandFileName(ProjDb)) then Kept:= Kept + [D];
    Result:= Kept;
  end;

  { Then reorder by what the indexes ACTUALLY CONTAIN, when this run names a
    target file. `resolve-dbs --in <file>` has answered this correctly all along
    -- DoResolveDbsList calls OrderDbsByMembership -- but the DIAGNOSTIC had the
    ordering and the CONSUMERS did not, so a bare `lint <file>` took Result[0],
    i.e. the manifest's FIRST section, and opened an index that does not hold the
    file. Observed as `index schema v19 < v21` from ORM3's Micronite2027.sqlite
    while linting a YADF unit whose own index was current -- and the quiet form is
    worse than the warning: every store-backed per-file rule and every
    index-dependent autofix (CheckTypeAware, the naming fixes, hover, find-unit)
    silently consults a foreign project's symbols and returns a
    wrong-but-plausible answer.

    Target file resolved with DoLint's own precedence -- positional Path wins,
    else --file/--in -- so the two cannot disagree about which file the run is
    about. OrderDbsByMembership returns its input UNCHANGED when the path is
    empty or when no index contains it, so this is a no-op for the commands that
    name no file (the library-source case included) and for lint-all's directory
    targets. It runs AFTER the --project promotion above deliberately: an explicit
    --project is a stronger statement than membership, and OrderDbsByMembership
    takes ProjDb as its tiebreak, which is what ORM3's shared COMMON\ units need. }
  var TargetFile: string:= AArgs.Path;
  if TargetFile = '' then TargetFile:= AArgs.InFile;
  if TargetFile <> '' then
    Result:= OrderDbsByMembership(Result, ProjDb, TargetFile, DbContainsFile);
end; // function

end.
