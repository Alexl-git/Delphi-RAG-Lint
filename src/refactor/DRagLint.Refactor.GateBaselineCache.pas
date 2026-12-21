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
/// switches the cache off. Limit: a file the build reads from OUTSIDE the root (a library on the search path) is not in
/// the fingerprint; the ignored-after window and the switch are the answer to that.</remarks>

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

/// <summary>A fingerprint of the source tree the build of pProject reads.</summary>
/// <param name="pProject">The .dproj (or .dpr); its folder, or the repository root above it, is hashed.</param>
/// <returns>40 hex digits: SHA-1 over the sorted (relative path, content hash) pairs of the source-like files (.pas .inc
/// .dpr .dpk .dfm .fmx .dproj .rc .groupproj .dcr); build outputs, .res files and version-control folders are not in it.</returns>
/// <remarks>Content, not mtime: a rollback that restores the same bytes gives the same fingerprint.</remarks>
function GateTreeFingerprint(const pProject: string): string;

/// <summary>The entry file for a project and platform.</summary>
/// <param name="pProject">The .dproj being built.</param>
/// <param name="pPlatform">win32 / win64 (any case); '' = win64.</param>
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
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, System.JSON, System.Hash, System.DateUtils,
  System.Generics.Collections, System.Generics.Defaults, System.StrUtils,
  DRagLint.Core.Model;

const
  CCacheFolder   = 'drag-lint-gate-cache';
  CDefaultPlatform = 'win64';
  CSourceExts: array[0..9] of string = ('.pas', '.inc', '.dpr', '.dpk', '.dfm', '.fmx', '.dproj', '.rc', '.groupproj', '.dcr');
  CSkipFolders: array[0..6] of string = ('.git', '.hg', '_d-rag', '__history', '__recovery', 'win32', 'win64');
  CKeyFingerprint = 'fingerprint';
  CKeyStored      = 'stored';
  CKeyMessages    = 'messages';

function RootOf(const pProject: string): string;
begin
  Result:= ExtractFilePath(ExpandFileName(pProject));
  var Dir:= ExcludeTrailingPathDelimiter(Result);
  while Dir <> '' do
  begin
    if TDirectory.Exists(TPath.Combine(Dir, '.git')) or TFile.Exists(TPath.Combine(Dir, '.git')) or TDirectory.Exists(TPath.Combine(Dir, '.hg')) then
      Exit(IncludeTrailingPathDelimiter(Dir));
    var Up:= ExtractFilePath(Dir);
    if (Up = '') or SameText(ExcludeTrailingPathDelimiter(Up), Dir) then Break;
    Dir:= ExcludeTrailingPathDelimiter(Up);
  end;
end;

procedure CollectSources(const pDir: string; pFiles: TList<string>);
begin
  for var F: string in TDirectory.GetFiles(pDir) do  // dl:ok taint-path-traversal@4855 -- REVIEWED 2026-12-21 path comes from the project's own units / Studio install path, not user input; the registry flow is over-approximated (FP-3.md)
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

function GateCacheFile(const pProject, pPlatform: string): string;
begin
  if GetEnvironmentVariable(CGateCacheOffVar) = '1' then Exit('');
  var Dir:= GetEnvironmentVariable(CGateCacheDirVar);
  if Dir = '' then Dir:= TPath.Combine(TPath.GetTempPath, CCacheFolder);
  var Platform:= if pPlatform = '' then CDefaultPlatform else LowerCase(pPlatform);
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
      if not ForceDirectories(ExtractFilePath(pCacheFile)) then Exit;
      var Tmp:= pCacheFile + '.' + IntToStr(GetCurrentProcessId) + '.tmp';
      TFile.WriteAllText(Tmp, Root.ToJSON, TEncoding.UTF8);
      System.SysUtils.DeleteFile(pCacheFile);  // an absent entry is the normal case; the move below reports a real failure
      TFile.Move(Tmp, pCacheFile);  // two gate runs racing: the later rename wins; either entry is valid for its own fingerprint
    except  // dl:ok try-except-swallowed@065c -- REVIEWED 2026-12-21 best effort by contract: a cache that cannot be written is only a later miss, the gate still builds
      on EInOutError do Exit;
    end;
  finally
    Root.Free;
  end;
end;

end.
