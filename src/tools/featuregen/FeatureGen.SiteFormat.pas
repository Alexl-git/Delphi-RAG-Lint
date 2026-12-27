unit FeatureGen.SiteFormat;

{ The website format config: features\site-format.json. Every value of spec
  5.2 that WWW may still change lives there, not in code. }

interface

uses
  System.SysUtils
  , FeatureGen.Live
  , FeatureGen.Model
  ;

type
  /// <summary>Parsed features\site-format.json.</summary>
  /// <remarks>Help is set by the caller and is NOT owned; nil means usage falls back to "drag-lint verb".</remarks>
  TSiteFormat = record
    /// <summary>Website root, repo-relative.</summary>
    Root: string;
    Product: string;
    /// <summary>Front matter keys in output order.</summary>
    FrontMatterKeys: TArray<string>;
    IncludeStatuses: TArray<string>;
    ExcludeAudiences: TArray<string>;
    FenceDefaultLang: string;
    /// <summary>Opening Markdown sentence of index.md.</summary>
    MicroniteIndex: string;
    /// <summary>Opening Markdown sentence of whats-new.md.</summary>
    MicroniteWhatsNew: string;
    ImageDir: string;
    /// <summary>Repo-relative engine exe path.</summary>
    Engine: string;
    /// <summary>Repo-relative path of the docs-sync exemptions TSV (kind, key, reason) that lists the verbs undocumented on purpose.</summary>
    UndocumentedSource: string;
    /// <summary>Cli verbs on the verb rows of UndocumentedSource; an entry with such a verb is not on the site. Filled by LoadSiteFormat.</summary>
    ExcludedVerbs: TArray<string>;
    /// <summary>Wiki page names (no .md, any case) of GENERATED pages; an entry naming one has no wiki page of its own.</summary>
    GeneratedWikiPages: TArray<string>;
    Help: TLiveHelp;
    /// <summary>Product version for the per-page updated value; set by BuildSite from its TSitePages. '' (default): updated falls back to verified.build, lastVerified build, since.</summary>
    Version: string;
  end;

/// <summary>Reads features\site-format.json.</summary>
/// <param name="pRepo">Repo root holding features\.</param>
/// <returns>The format; Help is nil; ExcludedVerbs is read from UndocumentedSource.</returns>
/// <exception cref="EFeatureJson">The file is missing or malformed.</exception>
/// <exception cref="EFeatureGen">undocumentedSource is missing, or it holds no verb row (never read as empty).</exception>
function LoadSiteFormat(const pRepo: string): TSiteFormat;

/// <summary>The engine every featuregen verb harvests --help / menu / rules from: ONE resolution for build, check, find, verify, audit, import-help and dump-live.</summary>
/// <param name="pRepo">Repo root (holds features\site-format.json).</param>
/// <param name="pExplicit">The --engine value, '' when not given.</param>
/// <param name="pEnvEngine">The DRAGLINT_EXE value, '' when unset.</param>
/// <returns>Full path of an existing drag-lint.exe: pExplicit, else pEnvEngine, else the repo's site-format default.</returns>
/// <exception cref="EFeatureGen">The chosen file does not exist; or none was named in a linked git worktree (its .git is a file), where the checkout's own (deployed, possibly stale) engine is never taken silently; or the folder rules beside it holds no .scm file: rules --json then names only the built-in rules and still exits 0, and the pages would lose the others.</exception>
/// <remarks>Never falls back to another engine and never only warns: a missing engine stops the run. Pure apart from file tests.</remarks>
function ResolveEngineWith(const pRepo, pExplicit, pEnvEngine: string): string;

/// <summary>ResolveEngineWith with DRAGLINT_EXE read from the environment.</summary>
/// <param name="pRepo">Repo root.</param>
/// <param name="pExplicit">The --engine value, '' when not given.</param>
/// <returns>See ResolveEngineWith.</returns>
/// <exception cref="EFeatureGen">See ResolveEngineWith.</exception>
function ResolveEngine(const pRepo, pExplicit: string): string;

/// <summary>Reads the keys of the verb rows of a docs-sync exemptions TSV (kind<TAB>key<TAB>reason; # comment lines and flag rows are skipped).</summary>
/// <param name="pFile">Full path of the file.</param>
/// <returns>The verb keys, in file order.</returns>
/// <exception cref="EFeatureGen">The file is missing or holds no verb row.</exception>
function ReadUndocumentedVerbs(const pFile: string): TArray<string>;

/// <summary>True when an entry belongs on the site: SiteIncludes holds and none of its cli verbs is in ExcludedVerbs.</summary>
/// <param name="pFmt">Format.</param>
/// <param name="pEntry">The entry.</param>
/// <returns>Whether the entry gets a page and may be linked.</returns>
function EntryOnSite(const pFmt: TSiteFormat; const pEntry: TFeatureEntry): Boolean;

/// <summary>True when an entry belongs on the site.</summary>
/// <param name="pFmt">Format holding the include/exclude lists.</param>
/// <param name="pStatus">Entry status.</param>
/// <param name="pAudience">Entry audience ('' when absent).</param>
/// <returns>Status is in IncludeStatuses and audience is not in ExcludeAudiences.</returns>
function SiteIncludes(const pFmt: TSiteFormat; const pStatus, pAudience: string): Boolean;

/// <summary>True when a wikiPage value names a generated page (GeneratedWikiPages).</summary>
/// <param name="pFmt">Format.</param>
/// <param name="pPage">wikiPage value, with or without .md; '' is not generated.</param>
/// <returns>Case-insensitive match against GeneratedWikiPages; such an entry gets a leaf without Details and no wiki-map row.</returns>
function IsGeneratedWikiPage(const pFmt: TSiteFormat; const pPage: string): Boolean;

implementation

uses
  System.IOUtils
  , System.JSON
  , FeatureGen.Json
  , FeatureGen.Output
  ;

function Strs(pObj: TJSONValue; const pName: string): TArray<string>;
var
  lV: TJSONValue;
  i: Integer;
begin
  SetLength(Result, 0);
  if pObj is not TJSONObject then
    Exit;
  lV := TJSONObject(pObj).GetValue(pName);
  if lV is not TJSONArray then
    Exit;
  SetLength(Result, TJSONArray(lV).Count);
  for i := 0 to High(Result) do
    Result[i] := TJSONArray(lV).Items[i].Value;
end;

function ReadUndocumentedVerbs(const pFile: string): TArray<string>;
var
  lLine: string;
  lCols: TArray<string>;
begin
  if not TFile.Exists(pFile) then
    raise EFeatureGen.CreateFmt('undocumented-verb source not found: %s', [pFile]);
  SetLength(Result, 0);
  for lLine in TFile.ReadAllLines(pFile) do
  begin
    if (lLine = '') or lLine.StartsWith('#') then
      Continue;
    lCols := lLine.Split([#9]);
    if (Length(lCols) >= 2) and (lCols[0] = 'verb') and (lCols[1] <> '') then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := lCols[1];
    end;
  end;
  if Length(Result) = 0 then
    raise EFeatureGen.CreateFmt('no verb rows (undocumented-on-purpose list) found in %s', [pFile]);
end;
function IsGeneratedWikiPage(const pFmt: TSiteFormat; const pPage: string): Boolean;
var
  lS, lName: string;
begin
  Result := False;
  lName := pPage;
  if SameText(ExtractFileExt(lName), '.md') then
    lName := Copy(lName, 1, Length(lName) - 3);  // dl:ok magic-literal@58e2 -- REVIEWED 2026-10-19: a width, index or ASCII bound that is its own meaning at this spot; a named constant would only rename it
  if lName = '' then
    Exit;
  for lS in pFmt.GeneratedWikiPages do
    if SameText(lS, lName) then
      Result := True;
end;

function EntryOnSite(const pFmt: TSiteFormat; const pEntry: TFeatureEntry): Boolean;
var
  lS: TSurface;
  lV: string;
begin
  Result := SiteIncludes(pFmt, pEntry.Status, pEntry.Audience);
  for lS in pEntry.Surfaces do
    if lS.Kind = 'cli' then
      for lV in pFmt.ExcludedVerbs do
        if lV = lS.Verb then
          Result := False;
end;

function LoadSiteFormat(const pRepo: string): TSiteFormat;
var
  lRoot, lMic: TJSONValue;
begin
  Result := Default(TSiteFormat);
  lRoot := ReadJsonFile(TPath.Combine(pRepo, 'features\site-format.json'));
  try
    Result.Root := Prop(lRoot, 'root');
    Result.Product := Prop(lRoot, 'product');
    Result.FrontMatterKeys := Strs(lRoot, 'frontMatterKeys');
    Result.IncludeStatuses := Strs(lRoot, 'includeStatuses');
    Result.ExcludeAudiences := Strs(lRoot, 'excludeAudiences');
    Result.FenceDefaultLang := Prop(lRoot, 'fenceDefaultLang');
    lMic := nil;
    if lRoot is TJSONObject then
      lMic := TJSONObject(lRoot).GetValue('micronite');
    Result.MicroniteIndex := Prop(lMic, 'index');
    Result.MicroniteWhatsNew := Prop(lMic, 'whatsNew');
    Result.ImageDir := Prop(lRoot, 'imageDir');
    Result.Engine := Prop(lRoot, 'engine');
    Result.GeneratedWikiPages := Strs(lRoot, 'generatedWikiPages');
    Result.UndocumentedSource := Prop(lRoot, 'undocumentedSource');
    if Result.UndocumentedSource = '' then
      raise EFeatureGen.Create('site-format.json: undocumentedSource is missing');
    Result.ExcludedVerbs := ReadUndocumentedVerbs(TPath.Combine(pRepo, Result.UndocumentedSource));
  finally
    lRoot.Free;
  end;
end;

function SiteIncludes(const pFmt: TSiteFormat; const pStatus, pAudience: string): Boolean;
var
  lS: string;
begin
  Result := False;
  for lS in pFmt.IncludeStatuses do
    if lS = pStatus then
      Result := True;
  for lS in pFmt.ExcludeAudiences do
    if lS = pAudience then
      Result := False;
end;

{ the engine reads its .scm rules from the folder beside it and says nothing when that is not there }
procedure CheckRuleFiles(const pEngine: string);
const
  RULES_DIR = 'rules';
  RULE_FILES = '*.scm';
begin
  var Dir := TPath.Combine(ExtractFileDir(TPath.GetFullPath(pEngine)), RULES_DIR);
  if not TDirectory.Exists(Dir) then
    raise EFeatureGen.CreateFmt('the engine %s has no rules folder: %s is missing, so it knows only a part of the rules; copy the folder rules of the repository there. Nothing was written.', [pEngine, Dir]);
  if Length(TDirectory.GetFiles(Dir, RULE_FILES)) = 0 then
    raise EFeatureGen.CreateFmt('the engine %s has no rule files: %s holds no %s, so it knows only a part of the rules; copy the folder rules of the repository there. Nothing was written.', [pEngine, Dir, RULE_FILES]);
end;

function ResolveEngineWith(const pRepo, pExplicit, pEnvEngine: string): string;
begin
  if pExplicit <> '' then
    Result := pExplicit
  else if pEnvEngine <> '' then
    Result := pEnvEngine
  else
  begin
    if TFile.Exists(TPath.Combine(pRepo, '.git')) then
      raise EFeatureGen.Create('no engine named and ' + pRepo + ' is a git worktree: pass --engine <drag-lint.exe> or set DRAGLINT_EXE (a worktree never takes the checkout''s own engine silently)');
    Result := TPath.Combine(pRepo, LoadSiteFormat(pRepo).Engine);
  end;
  Result := TPath.GetFullPath(Result); { a relative path means the folder featuregen was started in }
  if not TFile.Exists(Result) then
    raise EFeatureGen.Create('engine not found: ' + Result + ' (' + (if pExplicit <> '' then '--engine' else if pEnvEngine <> '' then 'DRAGLINT_EXE' else 'the site-format default') + '); pass --engine <drag-lint.exe> or set DRAGLINT_EXE');
  CheckRuleFiles(Result);
end;

function ResolveEngine(const pRepo, pExplicit: string): string;
begin
  Result := ResolveEngineWith(pRepo, pExplicit, GetEnvironmentVariable('DRAGLINT_EXE'));
end;

end.
