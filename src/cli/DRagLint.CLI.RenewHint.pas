unit DRagLint.CLI.RenewHint;

{ 2.7 HINTS27: the ONE place that words the command which renews an index. Every hint that used to say
  `index --project <file.dproj>` asks here: a database a manifest section writes is renewed by that
  section; else by the project file that is really on disk (.dproj, .dpr or .dpk). }

interface

uses
  DRagLint.Core.Interfaces,
  DRagLint.Index.Freshness;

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
  DRagLint.Core.Encoding,
  DRagLint.Core.Model,
  DRagLint.Project.Coherence,
  DRagLint.Index.Manifest,
  DRagLint.Refactor.MultiProjectRename;

const
  { the DB meta key and value that Common.SCAN_TYPE_KEY / _PROJECT name; not taken from there: no cycle }
  RENEW_SCAN_KEY     = 'scan_type';
  RENEW_SCAN_PROJECT = 'project';

var
  GHintManifest: string = ''; { full path of the --config file, or '' }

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
  Result:= Format('index --project %s --db "%s"%s%s', [Target, ADbPath, AOptions, Config]);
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
