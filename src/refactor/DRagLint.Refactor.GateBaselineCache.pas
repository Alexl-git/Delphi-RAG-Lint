unit DRagLint.Refactor.GateBaselineCache;  // dl:ok cycle-participant-unit@069f -- REVIEWED 2026-12-21 implementation-section back-reference between the gate and its baseline cache; no interface cycle

/// <summary>The compile gate's baseline-build cache (2.2 FIXERGATE): build 1 of one gated rewrite is the same build as
/// build 2 of the one before it when no source file changed in between, so a loop of one-file `lint --fix --apply` runs
/// (132 s each: two ~65 s builds) pays for ONE baseline build, not one per file.</summary>
/// <remarks>
/// A cache entry is the messages of a clean build, keyed by a fingerprint of the SOURCE TREE (the content of every
/// source-like file under the repository root, or under the project folder when no .git / .hg folder is above it), so a
/// hand edit, another lane's edit or a rollback that restores different bytes is a miss, and a rollback that restores
/// the same bytes is a hit (mtimes are not part of the key). Only a clean (Ok, not timed out) build is stored; the
/// after-build of a run is still ALWAYS run, so nothing is written unchecked. The entry file lives in the temp folder
/// (DRAGLINT_GATE_CACHE_DIR names another) and is ignored after CGateCacheMaxAgeHours. DRAGLINT_GATE_NO_BASELINE_CACHE=1
/// switches the cache off. Inputs from OUTSIDE the root (GateBaselineKey): the folders on the project's own search paths
/// and on the library path, as a listing of name + size + mtime of their unit/object files (not their content), and the
/// compiler configuration (rsvars.bat, EnvOptions.proj, the registry search path); a change there is a miss. What stays
/// outside the key: the content of a library file that keeps its name, size and mtime.</remarks>

interface

uses
  DRagLint.Refactor.CompileGate;

const
  /// <summary>A cache entry older than this is a miss.</summary>
  CGateCacheMaxAgeHours = 12;
  /// <summary>Environment switch: '1' = no baseline cache (every gate run builds its baseline).</summary>
  CGateCacheOffVar = 'DRAGLINT_GATE_NO_BASELINE_CACHE';
  /// <summary>Environment override of the folder that holds the entry files.</summary>
  CGateCacheDirVar = 'DRAGLINT_GATE_CACHE_DIR';

/// <summary>The root of the source tree the build of pProject reads: the nearest folder at or above the project folder that
/// holds a .git (folder or file) or .hg folder.</summary>
/// <param name="pProject">The .dproj (or .dpr).</param>
/// <returns>That folder with a trailing path delimiter; the project folder when no folder above it is a repository root.</returns>
/// <remarks>Independent of the current folder: a drive root is probed as 'C:\.git', never as the drive-relative 'C:.git'
/// (2.4 GENPACWD24).</remarks>
function RootOf(const pProject: string): string;

/// <summary>The platform a check build of pProject is made for.</summary>
/// <param name="pProject">The .dproj (a .dpr is read through the .dproj beside it).</param>
/// <param name="pPlatform">The platform asked for (any case); '' = none.</param>
/// <returns>pPlatform, else the platform the project itself says, else win64; in lower case.</returns>
/// <remarks>2.13: '' was win64 always, so a project for Win32 alone was built for a platform it has no libraries for and every
/// gated rewrite of it was refused (dirty-baseline).</remarks>
function GatePlatform(const pProject, pPlatform: string): string;

/// <summary>A fingerprint of the source tree the build of pProject reads.</summary>
/// <param name="pProject">The .dproj (or .dpr); its folder, or the repository root above it, is hashed.</param>
/// <returns>40 hex digits: SHA-1 over the sorted (relative path, content hash) pairs of the source-like files (.pas .inc
/// .dpr .dpk .dfm .fmx .dproj .rc .groupproj .dcr); build outputs, .res files and version-control folders are not in it.</returns>
/// <remarks>Content, not mtime: a rollback that restores the same bytes gives the same fingerprint.</remarks>
function GateTreeFingerprint(const pProject: string): string;

/// <summary>The key a baseline cache entry is stored under: the source tree PLUS the build inputs outside it.</summary>
/// <param name="pProject">The .dproj being built.</param>
/// <param name="pPlatform">win32 / win64 (any case); '' = GatePlatform.</param>
/// <returns>40 hex digits: SHA-1 over GateTreeFingerprint and GateInputsFingerprint.</returns>
function GateBaselineKey(const pProject, pPlatform: string): string;

/// <summary>A fingerprint of what the build reads from OUTSIDE the source tree.</summary>
/// <param name="pProject">The .dproj being built; its DCC_UnitSearchPath / DCC_IncludePath / DCC_ResourcePath / DCC_ObjPath
/// folders are listed.</param>
/// <param name="pPlatform">win32 / win64 (any case); '' = GatePlatform.</param>
/// <returns>40 hex digits: SHA-1 over (a) a listing (name, size, mtime; not content, not recursive) of the unit, object and
/// resource files of every search-path folder outside the repository root, from the project and from the library path
/// (EnvOptions.proj DelphiLibraryPath, the registry Search Path of the platform), and (b) the compiler configuration:
/// size and mtime of rsvars.bat and EnvOptions.proj, and the registry search path text.</returns>
/// <remarks>Macros $(BDS), $(Platform), $(Config) and environment variables are expanded; an unexpandable folder is hashed
/// as its text. A folder that does not exist hashes as absent, so creating it is a change.</remarks>
function GateInputsFingerprint(const pProject, pPlatform: string): string;

/// <summary>The entry file for a project and platform.</summary>
/// <param name="pProject">The .dproj being built.</param>
/// <param name="pPlatform">win32 / win64 (any case); '' = GatePlatform.</param>
/// <returns>The file path; '' when the cache is switched off (CGateCacheOffVar = 1).</returns>
function GateCacheFile(const pProject, pPlatform: string): string;

/// <summary>Reads a cached baseline.</summary>
/// <param name="pCacheFile">GateCacheFile's answer; '' = False.</param>
/// <param name="pFingerprint">GateTreeFingerprint now; the entry must carry the same one.</param>
/// <param name="pOutcome">The clean build's Ok, Messages and Errors (empty); Seconds 0; Log empty.</param>
/// <returns>True on a hit: the entry exists, is not older than CGateCacheMaxAgeHours and has the same fingerprint.</returns>
function TryLoadGateBaseline(const pCacheFile, pFingerprint: string; out pOutcome: TBuildOutcome): Boolean;

/// <summary>Writes the entry for a clean build; best effort (a cache that cannot be written is a later miss).</summary>
/// <param name="pCacheFile">GateCacheFile's answer; '' = nothing.</param>
/// <param name="pFingerprint">The tree state the build ran on.</param>
/// <param name="pOutcome">Stored only when Ok and not TimedOut.</param>
procedure StoreGateBaseline(const pCacheFile, pFingerprint: string; const pOutcome: TBuildOutcome);

implementation

uses
  DRagLint.Core.Encoding,
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, System.JSON, System.Hash, System.DateUtils,
  System.Generics.Collections, System.Generics.Defaults, System.StrUtils, System.RegularExpressions, DRagLint.Core.DelphiName, System.Win.Registry,
  DRagLint.Core.StudioEnv, DRagLint.Core.Model, DRagLint.Core.DirWalk, DRagLint.Project.DefineProfile;

const
  CCacheFolder   = 'drag-lint-gate-cache';
  CDefaultPlatform = 'win64';
  CSourceExts: array[0..9] of string = ('.pas', '.inc', '.dpr', '.dpk', '.dfm', '.fmx', '.dproj', '.rc', '.groupproj', '.dcr');
  CSkipFolders: array[0..6] of string = ('.git', '.hg', '_d-rag', '__history', '__recovery', 'win32', 'win64');
  CLibraryExts: array[0..9] of string = ('.pas', '.inc', '.dcu', '.dcp', '.obj', '.o', '.res', '.dfm', '.fmx', '.lib');
  CProjectPathTags: array[0..3] of string = ('DCC_UnitSearchPath', 'DCC_IncludePath', 'DCC_ResourcePath', 'DCC_ObjPath');
  CKeyFingerprint = 'fingerprint';
  CKeyStored      = 'stored';
  CKeyMessages    = 'messages';

function RootOf(const pProject: string): string;
begin
  Result:= ExtractFilePath(ExpandFileName(pProject));
  var Dir:= ExcludeTrailingPathDelimiter(Result);
  while Dir <> '' do
  begin
    { IncludeTrailingPathDelimiter, not TPath.Combine: 'C:' + '.git' is relative to the current folder of C: }
    var Slashed:= IncludeTrailingPathDelimiter(Dir);
    if TDirectory.Exists(Slashed + '.git') or TFile.Exists(Slashed + '.git') or TDirectory.Exists(Slashed + '.hg') then
      Exit(Slashed);
    var Up: string:= ParentDirOrEmpty(Dir);
    if Up = '' then Break;
    Dir:= Up;
  end;
end;

procedure CollectSources(const pDir: string; pFiles: TList<string>);
begin
  for var F: string in TDirectory.GetFiles(pDir) do
    if MatchText(ExtractFileExt(F), CSourceExts) then pFiles.Add(F);
  for var D: string in TDirectory.GetDirectories(pDir) do
    if not MatchText(ExtractFileName(D), CSkipFolders) then CollectSources(D, pFiles);
end;

function GateTreeFingerprint(const pProject: string): string;
begin
  var Root:= RootOf(pProject);
  var Files:= TList<string>.Create;
  try
    CollectSources(Root, Files);
    Files.Sort(TComparer<string>.Construct(function(const pA, pB: string): Integer
      begin
        Result:= CompareText(pA, pB);
      end));
    var Sha:= THashSHA1.Create;
    for var F: string in Files do
    begin
      var Bytes:= TFile.ReadAllBytes(F);
      Sha.Update(LowerCase(Copy(F, Length(Root) + 1, MaxInt)) + '|' + IntToStr(Length(Bytes)) + '|');
      Sha.Update(Bytes);
    end;
    Result:= Sha.HashAsString;
  finally
    Files.Free;
  end;
end;

function GateBaselineKey(const pProject, pPlatform: string): string;
begin
  Result:= THashSHA1.GetHashString(GateTreeFingerprint(pProject) + '|' + GateInputsFingerprint(pProject, pPlatform));
end;

function StatOf(const pFile: string): string;
begin
  var SR: TSearchRec;
  Result:= 'absent';
  if FindFirst(pFile, faAnyFile, SR) = 0 then
  begin
    Result:= IntToStr(SR.Size) + '|' + IntToStr(Int64(SR.FindData.ftLastWriteTime.dwHighDateTime) shl 32 or SR.FindData.ftLastWriteTime.dwLowDateTime);
    System.SysUtils.FindClose(SR);
  end;
end;

function ExpandMacros(const pText, pPlatform, pProjectDir: string): string;
begin
  Result:= pText;
  var Studio:= ExcludeTrailingPathDelimiter(TStudioEnv.RootOrEmpty);
  for var M: TMatch in TNameRegEx.Matches(pText, '\$\(([A-Za-z0-9_]+)\)') do
  begin
    var Name:= M.Groups[1].Value;
    var Value:= '';
    if SameText(Name, 'BDS') then Value:= Studio
    else if SameText(Name, 'Platform') then Value:= if SameText(pPlatform, 'win32') then 'Win32' else 'Win64'
    else if SameText(Name, 'Config') then Value:= 'Debug'
    else if SameText(Name, 'ProjectDir') then Value:= ExcludeTrailingPathDelimiter(pProjectDir)
    else Value:= GetEnvironmentVariable(Name);
    if Value <> '' then Result:= StringReplace(Result, M.Value, Value, [rfReplaceAll, rfIgnoreCase]);
  end;
end;

{ Adds the folders of a ';' list: macros expanded, relative paths read from the project folder; folders under the
  repository root are skipped (the tree fingerprint owns them). }
procedure AddFolders(const pList, pPlatform, pProjectDir, pRoot: string; pDirs: TStrings);
begin
  for var Item: string in pList.Split([';']) do
  begin
    var P:= Trim(ExpandMacros(Item, pPlatform, pProjectDir));
    if P = '' then Continue;
    if not P.Contains('$(') and not TPath.IsPathRooted(P) then P:= TPath.Combine(pProjectDir, P);
    if not P.Contains('$(') then P:= IncludeTrailingPathDelimiter(TPath.GetFullPath(P));
    if StartsText(pRoot, P) then Continue;
    if pDirs.IndexOf(LowerCase(P)) < 0 then pDirs.Add(LowerCase(P));
  end;
end;

function TagValues(const pText, pTag: string): TArray<string>;
begin
  Result:= nil;
  for var M: TMatch in TNameRegEx.Matches(pText, '<' + pTag + '>([^<]*)</' + pTag + '>', [roIgnoreCase]) do
    Result:= Result + [M.Groups[1].Value];
end;

function FolderListing(const pDir: string): string;
begin
  if not TDirectory.Exists(pDir) then Exit(pDir + '|absent');
  var Lines:= TStringList.Create;
  try
    var SR: TSearchRec;
    if FindFirst(pDir + '*', faAnyFile and not faDirectory, SR) = 0 then
    try
      repeat
        if MatchText(LowerCase(ExtractFileExt(SR.Name)), CLibraryExts) then
          Lines.Add(LowerCase(SR.Name) + '|' + StatOf(pDir + SR.Name));
      until FindNext(SR) <> 0;
    finally
      System.SysUtils.FindClose(SR);
    end;
    Lines.Sort;
    Result:= pDir + '|' + IntToStr(Lines.Count) + '|' + THashSHA1.GetHashString(Lines.Text);
  finally
    Lines.Free;
  end;
end;

function GatePlatform(const pProject, pPlatform: string): string;
var
  Config: string;
begin
  Result:= pPlatform;
  if Result = '' then ReadDprojActiveSelection(ChangeFileExt(ExpandFileName(pProject), '.dproj'), Result, Config);
  Result:= if Result = '' then CDefaultPlatform else LowerCase(Result);
end;

function GateInputsFingerprint(const pProject, pPlatform: string): string;
begin
  var Project:= ExpandFileName(pProject);
  var ProjectDir:= ExtractFilePath(Project);
  var Root:= LowerCase(RootOf(pProject));
  var Dirs:= TStringList.Create;
  var Sha:= THashSHA1.Create;
  try
    var Platform:= GatePlatform(pProject, pPlatform);
    var Proj:= if SameText(ExtractFileExt(Project), '.dproj') and TFile.Exists(Project) then TSourceFile.ReadAllText(Project) else '';
    for var Tag: string in CProjectPathTags do
      for var V: string in TagValues(Proj, Tag) do AddFolders(V, Platform, ProjectDir, Root, Dirs);
    { the compiler configuration: rsvars.bat, EnvOptions.proj, the registry search path }
    var Studio:= ExcludeTrailingPathDelimiter(TStudioEnv.RootOrEmpty);
    Sha.Update('rsvars|' + BuildEnvBat + '|' + StatOf(BuildEnvBat) + #10);
    var Env:= TPath.Combine(GetEnvironmentVariable('APPDATA'), 'Embarcadero\BDS\' + ExtractFileName(Studio) + '\EnvOptions.proj');
    Sha.Update('envoptions|' + StatOf(Env) + #10);
    if TFile.Exists(Env) then
      for var V: string in TagValues(TSourceFile.ReadAllText(Env), 'DelphiLibraryPath') do AddFolders(V, Platform, ProjectDir, Root, Dirs);
    var Reg:= TRegistry.Create(KEY_READ);
    try
      Reg.RootKey:= HKEY_CURRENT_USER;
      var Key:= 'Software\Embarcadero\BDS\' + ExtractFileName(Studio) + '\Library\' + (if Platform = 'win32' then 'Win32' else 'Win64');
      if Reg.OpenKeyReadOnly(Key) and Reg.ValueExists('Search Path') then
      begin
        var Path:= Reg.ReadString('Search Path');
        Sha.Update('regpath|' + Path + #10);
        AddFolders(Path, Platform, ProjectDir, Root, Dirs);
      end;
    finally
      Reg.Free;
    end;
    Dirs.Sort;
    for var D: string in Dirs do Sha.Update('dir|' + FolderListing(D) + #10);
    Result:= Sha.HashAsString;
  finally
    Dirs.Free;
  end;
end;
function GateCacheFile(const pProject, pPlatform: string): string;
begin
  if GetEnvironmentVariable(CGateCacheOffVar) = '1' then Exit('');
  var Dir:= GetEnvironmentVariable(CGateCacheDirVar);
  if Dir = '' then Dir:= TPath.Combine(TPath.GetTempPath, CCacheFolder);
  var Platform:= GatePlatform(pProject, pPlatform);
  Result:= TPath.Combine(Dir, THashSHA1.GetHashString(LowerCase(ExpandFileName(pProject)) + '|' + Platform) + '.json');
end;

function TryLoadGateBaseline(const pCacheFile, pFingerprint: string; out pOutcome: TBuildOutcome): Boolean;
begin
  pOutcome:= Default(TBuildOutcome);
  Result:= False;
  if (pCacheFile = '') or (pFingerprint = '') or not TFile.Exists(pCacheFile) then Exit;
  try
    var Root:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pCacheFile, TEncoding.UTF8)) as TJSONObject;
    if not Assigned(Root) then Exit;
    try
      var Print, Stored: string;
      var Items: TJSONArray;
      if not (Root.TryGetValue<string>(CKeyFingerprint, Print) and Root.TryGetValue<string>(CKeyStored, Stored)
        and Root.TryGetValue<TJSONArray>(CKeyMessages, Items)) then Exit;
      var When: TDateTime;
      if (Print <> pFingerprint) or not TryISO8601ToDate(Stored, When, False) or (HoursBetween(Now, When) >= CGateCacheMaxAgeHours) then Exit;
      for var Item: TJSONValue in Items do
      begin
        var F:= Default(TCompilerFinding);
        F.RawPath:= Item.GetValue<string>('file');
        F.Code   := Item.GetValue<string>('code');
        F.Severity:= Item.GetValue<string>('severity');
        F.LineNo := Item.GetValue<Integer>('line');
        F.ColNo  := Item.GetValue<Integer>('col');
        F.Message:= Item.GetValue<string>('message');
        pOutcome.Messages:= pOutcome.Messages + [F];
      end;
      pOutcome.Ok:= True;
      Result:= True;
    finally
      Root.Free;
    end;
  except
    on EJSONException do Result:= False; // a damaged entry is a miss
    on EInOutError do Result:= False;
  end;
  if not Result then pOutcome:= Default(TBuildOutcome);
end;

procedure StoreGateBaseline(const pCacheFile, pFingerprint: string; const pOutcome: TBuildOutcome);
begin
  if (pCacheFile = '') or (pFingerprint = '') or not pOutcome.Ok or pOutcome.TimedOut then Exit;
  var Root:= TJSONObject.Create;
  try
    Root.AddPair(CKeyFingerprint, pFingerprint);
    Root.AddPair(CKeyStored, DateToISO8601(Now, False));
    var Items:= TJSONArray.Create;
    Root.AddPair(CKeyMessages, Items);
    for var F: TCompilerFinding in pOutcome.Messages do
    begin
      var O:= TJSONObject.Create;
      O.AddPair('file', F.RawPath).AddPair('code', F.Code).AddPair('severity', F.Severity)
        .AddPair('line', TJSONNumber.Create(F.LineNo)).AddPair('col', TJSONNumber.Create(F.ColNo)).AddPair('message', F.Message);
      Items.AddElement(O);
    end;
    try
      if not TryCreateFolder(ExtractFilePath(pCacheFile)) then Exit;
      var Tmp:= pCacheFile + '.' + IntToStr(GetCurrentProcessId) + '.tmp';
      TFile.WriteAllText(Tmp, Root.ToJSON, TEncoding.UTF8);
      System.SysUtils.DeleteFile(pCacheFile);  // an absent entry is the normal case; the move below reports a real failure
      TFile.Move(Tmp, pCacheFile);  // two gate runs racing: the later rename wins; either entry is valid for its own fingerprint
    except  // a cache that cannot be written is only a later miss, the gate still builds
      on EInOutError do Exit;
    end;
  finally
    Root.Free;
  end;
end;

end.
