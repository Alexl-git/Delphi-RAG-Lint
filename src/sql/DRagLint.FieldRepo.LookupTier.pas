unit DRagLint.FieldRepo.LookupTier;

{ drag-lint 1.62 -- lane LOOKUP-SPEC (commit 1, complete; edited by nobody else): the `fieldrepo.lookup.*` project
  settings of lookup source resolution (spec docs\superpowers\specs\2026-12-01-fieldrepo-lookup-source-design.md
  section 6.4; contract docs\superpowers\specs\2026-12-01-contracts-162.md sections 2.2 and 6).
  The keys live in the object "fieldrepo" -> "lookup" of _D-RAG\drag-lint-project.json. They are read from that
  file directly (the settings catalog of DRagLint.Project.Settings does not list them in 1.62), project file only:
  the tier is a project decision, not a machine one. Reading never raises: a bad value is the default plus one
  warning line. Pure RTL + System.JSON. }

interface

uses
  DRagLint.Project.Settings;

const
  /// <summary>WHERE text of a lookup row of DL_FIELDS_INFO on a database table: ISLOOKUP set and a DESTTABLE that is no
  /// dataset home (1.71: '@Form.Dataset' is a cache the form has, no table a resolver, the lint rule or a lookup layer can
  /// read). All three use it, so a row that gets a tier-3 wire line is in the registry.</summary>
  LOOKUP_ROW_WHERE = 'COALESCE("ISLOOKUP", 0) <> 0 AND TRIM(COALESCE("DESTTABLE", '''')) <> '''' AND ' +
    'SUBSTR(TRIM("DESTTABLE"), 1, 1) <> ''@''';
  /// <summary>The settings object that holds every lookup key: {"fieldrepo": {"lookup": {...}}}.</summary>
  LOOKUP_SETTINGS_KEY = 'fieldrepo.lookup';
  /// <summary>The table-load command the resolver treats as a loader when fieldrepo.lookup.load_commands is not
  /// set.</summary>
  LOOKUP_DEFAULT_LOAD_COMMAND = 'cmdTableLoad';
  /// <summary>Value of TLookupSettings.LocalComponent: a generated TFDTable (the default).</summary>
  LOOKUP_LOCAL_TABLE = 'table';
  /// <summary>Value of TLookupSettings.LocalComponent: a generated TFDQuery.</summary>
  LOOKUP_LOCAL_QUERY = 'query';
  /// <summary>Value of TLookupSettings.LayerImpl: the interface unit and the wiring only (the default).</summary>
  LOOKUP_IMPL_NONE = 'none';
  /// <summary>Value of TLookupSettings.LayerImpl: the ORM3 client + server implementation.</summary>
  LOOKUP_IMPL_ORM3 = 'orm3';

type
  /// <summary>One entry of fieldrepo.lookup.loaders: a routine that loads a table into a dataset.</summary>
  /// <remarks>
  /// Argument indexes are 0-based; -1 = the routine has no such argument.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.LookupFacts.pas) ?, declaration (DRagLint.FieldRepo.LookupTier.pas) ?, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.CodeDatasets (DRagLint.FieldRepo.LookupFacts.pas) ?, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.LoaderSettings (DRagLint.FieldRepo.LookupFacts.pas), DRagLint.FieldRepo.LookupTier.ReadLoaders (DRagLint.FieldRepo.LookupTier.pas) ?</para>
  /// <para>Used in units: DRagLint.FieldRepo.LookupFacts, DRagLint.FieldRepo.LookupTier</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLookupLoaderSetting = record
    /// <summary>Qualified or bare routine name, as written in the settings file.</summary>
    Routine: string;
    /// <summary>Index of the dataset argument, -1 = absent.</summary>
    DatasetArg: Integer;
    /// <summary>Index of the table-name argument, -1 = absent.</summary>
    TableArg: Integer;
    /// <summary>Index of the WHERE argument, -1 = absent.</summary>
    WhereArg: Integer;
  end;

  /// <summary>The effective fieldrepo.lookup.* settings of one project (spec 6.4).</summary>
  /// <remarks>
  /// Default(TLookupSettings) is NOT the default settings: use ReadLookupSettings(nil) or
  /// ParseLookupSettings('') for those (LocalComponent 'table', LayerImpl 'none', LoadCommands ['cmdTableLoad']).
  /// The two keys removed in 1.62 (layer.max_rows, layer.poll_seconds) have no field: they only add a
  /// warning.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.LookupFacts.pas) ?, declaration (DRagLint.FieldRepo.LookupLayer.pas) ?, DRagLint.CLI.RepoLookup.ReadSettings (DRagLint.CLI.RepoLookup.pas) ?, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.Create (DRagLint.FieldRepo.LookupFacts.pas) ?, DRagLint.FieldRepo.LookupTier.DefaultLookupSettings (DRagLint.FieldRepo.LookupTier.pas) (+25 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoLookup, DRagLint.FieldRepo.LookupFacts, DRagLint.FieldRepo.LookupLayer, DRagLint.FieldRepo.LookupLocal, DRagLint.FieldRepo.LookupSource, DRagLint.FieldRepo.LookupTables, DRagLint.FieldRepo.LookupTier</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLookupSettings = record
    /// <summary>fieldrepo.lookup.tier: 1, 2 or 3; 0 = not set (no fallback).</summary>
    Tier: Integer;
    /// <summary>fieldrepo.lookup.local.component: 'table' (default) or 'query'.</summary>
    LocalComponent: string;
    /// <summary>fieldrepo.lookup.local.module: root name of the data module that receives generated lookup sources;
    /// '' = not set.</summary>
    LocalModule: string;
    /// <summary>fieldrepo.lookup.layer.impl: 'none' (default) or 'orm3' ('orm' is read as 'orm3').</summary>
    LayerImpl: string;
    /// <summary>fieldrepo.lookup.layer.tables: tables added to the preload list.</summary>
    LayerTables: TArray<string>;
    /// <summary>fieldrepo.lookup.layer.tables_exclude: tables removed from the preload list.</summary>
    LayerTablesExclude: TArray<string>;
    /// <summary>fieldrepo.lookup.safe_members: members added to the safe list.</summary>
    SafeMembers: TArray<string>;
    /// <summary>fieldrepo.lookup.unsafe_members: members removed from the safe list.</summary>
    UnsafeMembers: TArray<string>;
    /// <summary>fieldrepo.lookup.load_commands: enum values that mark a table loader; default ['cmdTableLoad'].</summary>
    LoadCommands: TArray<string>;
    /// <summary>fieldrepo.lookup.loaders: routines whose arguments make a code-loaded holder provable.</summary>
    Loaders: TArray<TLookupLoaderSetting>;
    /// <summary>One line per removed key still present and per bad value (which then takes its default).</summary>
    Warnings: TArray<string>;
  end;

/// <summary>The lookup settings of a project.</summary>
/// <param name="pSettings">The project's settings store; nil = the defaults. Not freed here.</param>
/// <returns>The effective settings; bad values are replaced by their default and named in Warnings.</returns>
/// <remarks>
/// Reads pSettings.ProjectFile (the local overlay is not consulted). A missing file, a file that does not
/// parse and a missing fieldrepo.lookup object all give the defaults; the unparsable file adds a warning. Never
/// raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoLookup.ReadSettings (DRagLint.CLI.RepoLookup.pas), DRagLint.Lint.LookupSourceFiltered.CollectLookupSourceFiltered (DRagLint.Lint.LookupSourceFiltered.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.LookupTier.DefaultLookupSettings, DRagLint.FieldRepo.LookupTier.ParseLookupSettings, DRagLint.FieldRepo.LookupTier.Warn, System.SysUtils.TEncoding.GetUTF8</para>
/// <para>Returns: DefaultLookupSettings; ParseLookupSettings(Text)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.FieldRepo.LookupTier.DefaultLookupSettings"/>
/// <seealso cref="DRagLint.FieldRepo.LookupTier.ParseLookupSettings"/>
/// <seealso cref="DRagLint.FieldRepo.LookupTier.Warn"/>
/// <seealso cref="System.SysUtils.TEncoding.GetUTF8"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReadLookupSettings(pSettings: TProjectSettings): TLookupSettings;

/// <summary>The lookup settings held by one settings-file text.</summary>
/// <param name="pJson">The whole drag-lint-project.json text; '' = the defaults.</param>
/// <returns>As ReadLookupSettings.</returns>
/// <remarks>
/// The seam ReadLookupSettings and the tests share. Never raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.LookupTier.ReadLookupSettings (DRagLint.FieldRepo.LookupTier.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.LookupTier.Child, DRagLint.FieldRepo.LookupTier.DefaultLookupSettings, DRagLint.FieldRepo.LookupTier.ReadLookupObject, DRagLint.FieldRepo.LookupTier.Warn, System.JSON.TJSONValue.ParseJSONValue/3, System.SysUtils.TStringHelper.Trim/0, TJSONObject</para>
/// <para>Returns: DefaultLookupSettings</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DRagLint.FieldRepo.LookupTier.Child"/>
/// <seealso cref="DRagLint.FieldRepo.LookupTier.DefaultLookupSettings"/>
/// <seealso cref="DRagLint.FieldRepo.LookupTier.ReadLookupObject"/>
/// <seealso cref="DRagLint.FieldRepo.LookupTier.Warn"/>
/// <seealso cref="System.JSON.TJSONValue.ParseJSONValue"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParseLookupSettings(const pJson: string): TLookupSettings;  // dl:ok unused-public-symbol@acf2 -- REVIEWED 2026-12-01 INT 3b: public API pinned by its DUnit test project under tests\fieldrepo (outside the cli closure) and by contracts-162

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON;

const
  TIER_NONE = 0;
  TIER_MIN = 1;
  TIER_MAX = 3;
  ARG_ABSENT = -1;
  KEY_PREFIX = 'fieldrepo.lookup.';
  REMOVED_KEYS: array[0..1] of string = ('max_rows', 'poll_seconds');

function DefaultLookupSettings: TLookupSettings;
begin
  Result:= Default(TLookupSettings);
  Result.Tier:= TIER_NONE;
  Result.LocalComponent:= LOOKUP_LOCAL_TABLE;
  Result.LocalModule:= '';
  Result.LayerImpl:= LOOKUP_IMPL_NONE;
  Result.LoadCommands:= [LOOKUP_DEFAULT_LOAD_COMMAND];
end;

procedure Warn(var pSettings: TLookupSettings; const pText: string);
begin
  pSettings.Warnings:= pSettings.Warnings + [pText];
end;

function Child(pObj: TJSONObject; const pName: string): TJSONValue;
var
  Pair: TJSONPair;
begin
  Result:= nil;
  if pObj = nil then Exit;
  Pair:= pObj.Get(pName);
  if Pair <> nil then Result:= Pair.JsonValue;
end;

{ A string value; '' + no warning when absent; the default + a warning when not a string. }
function ReadText(pObj: TJSONObject; const pName, pKey, pDefault: string; var pSettings: TLookupSettings): string;
var
  V: TJSONValue;
begin
  Result:= pDefault;
  V:= Child(pObj, pName);
  if V = nil then Exit;
  if V is TJSONString then Exit(TJSONString(V).Value);
  Warn(pSettings, Format('%s%s: not a string, "%s" used', [KEY_PREFIX, pKey, pDefault]));
end;

{ One of pAllowed (case-insensitive, returned lowercase); the default + a warning otherwise. }
function ReadChoice(pObj: TJSONObject; const pName, pKey, pDefault: string; const pAllowed: array of string;
  var pSettings: TLookupSettings): string;
var
  Allowed: string;
begin
  Result:= ReadText(pObj, pName, pKey, pDefault, pSettings).Trim.ToLower;
  for Allowed in pAllowed do
    if Result = Allowed then Exit;
  Warn(pSettings, Format('%s%s: unknown value "%s", "%s" used', [KEY_PREFIX, pKey, Result, pDefault]));
  Result:= pDefault;
end;

{ A list of strings; pDefault when absent; pDefault + a warning when not an array of strings. }
function ReadList(pObj: TJSONObject; const pName, pKey: string; const pDefault: TArray<string>;
  var pSettings: TLookupSettings): TArray<string>;
var
  V, Item: TJSONValue;
begin
  Result:= pDefault;
  V:= Child(pObj, pName);
  if V = nil then Exit;
  if V is TJSONArray then
  begin
    Result:= nil;
    for Item in TJSONArray(V) do
    begin
      if Item is not TJSONString then
      begin
        Warn(pSettings, Format('%s%s: not a list of strings, default used', [KEY_PREFIX, pKey]));
        Exit(pDefault);
      end;
      Result:= Result + [TJSONString(Item).Value];
    end;
    Exit;
  end;
  Warn(pSettings, Format('%s%s: not a list of strings, default used', [KEY_PREFIX, pKey]));
end;

function ReadTier(pObj: TJSONObject; var pSettings: TLookupSettings): Integer;
var
  V: TJSONValue;
  N: Integer;
begin
  Result:= TIER_NONE;
  V:= Child(pObj, 'tier');
  if V = nil then Exit;
  if (V is TJSONNumber) and TryStrToInt(V.Value, N) and (N >= TIER_MIN) and (N <= TIER_MAX) then Exit(N);
  if (V is TJSONString) and TryStrToInt(TJSONString(V).Value.Trim, N) and (N >= TIER_MIN) and (N <= TIER_MAX) then
    Exit(N);
  Warn(pSettings, Format('%stier: "%s" is not 1, 2 or 3, not set', [KEY_PREFIX, V.Value]));
end;

{ An argument index of a loader entry: a whole number >= 0; absent = -1. }
function ReadArg(pObj: TJSONObject; const pName: string; pIndex: Integer; var pSettings: TLookupSettings): Integer;
var
  V: TJSONValue;
  N: Integer;
begin
  Result:= ARG_ABSENT;
  V:= Child(pObj, pName);
  if V = nil then Exit;
  if (V is TJSONNumber) and TryStrToInt(V.Value, N) and (N >= 0) then Exit(N);
  Warn(pSettings, Format('%sloaders[%d].%s: not an argument index, ignored', [KEY_PREFIX, pIndex, pName]));
end;

function ReadLoaders(pObj: TJSONObject; var pSettings: TLookupSettings): TArray<TLookupLoaderSetting>;
var
  V, Item: TJSONValue;
  Loader: TLookupLoaderSetting;
  I: Integer;
begin
  Result:= nil;
  V:= Child(pObj, 'loaders');
  if V = nil then Exit;
  if V is not TJSONArray then
  begin
    Warn(pSettings, KEY_PREFIX + 'loaders: not a list of objects, ignored');
    Exit;
  end;
  I:= 0;
  for Item in TJSONArray(V) do
  begin
    if (Item is TJSONObject) and (Child(TJSONObject(Item), 'routine') is TJSONString)
      and (TJSONString(Child(TJSONObject(Item), 'routine')).Value.Trim <> '') then
    begin
      Loader.Routine:= TJSONString(Child(TJSONObject(Item), 'routine')).Value.Trim;
      Loader.DatasetArg:= ReadArg(TJSONObject(Item), 'dataset', I, pSettings);
      Loader.TableArg:= ReadArg(TJSONObject(Item), 'table', I, pSettings);
      Loader.WhereArg:= ReadArg(TJSONObject(Item), 'where', I, pSettings);
      Result:= Result + [Loader];
    end
    else
      Warn(pSettings, Format('%sloaders[%d]: no "routine", ignored', [KEY_PREFIX, I]));
    Inc(I);
  end;
end;

const
  LOOKUP_IMPL_ORM_ALIAS = 'orm'; { accepted spelling of LOOKUP_IMPL_ORM3 }

procedure ReadLayer(pLayer: TJSONObject; var pSettings: TLookupSettings);
var
  Removed: string;
begin
  pSettings.LayerImpl:= ReadChoice(pLayer, 'impl', 'layer.impl', LOOKUP_IMPL_NONE, [LOOKUP_IMPL_NONE, LOOKUP_IMPL_ORM3, LOOKUP_IMPL_ORM_ALIAS],
    pSettings);
  if pSettings.LayerImpl = LOOKUP_IMPL_ORM_ALIAS then pSettings.LayerImpl:= LOOKUP_IMPL_ORM3;  { 'orm' = 'orm3' (INTROFIX item 5) }
  pSettings.LayerTables:= ReadList(pLayer, 'tables', 'layer.tables', nil, pSettings);
  pSettings.LayerTablesExclude:= ReadList(pLayer, 'tables_exclude', 'layer.tables_exclude', nil, pSettings);
  for Removed in REMOVED_KEYS do
    if Child(pLayer, Removed) <> nil then
      Warn(pSettings, Format('%slayer.%s is no longer used (1.62)', [KEY_PREFIX, Removed]));
end;

procedure ReadLookupObject(pLookup: TJSONObject; var pSettings: TLookupSettings);
var
  V: TJSONValue;
begin
  pSettings.Tier:= ReadTier(pLookup, pSettings);
  V:= Child(pLookup, 'local');
  if V is TJSONObject then
  begin
    pSettings.LocalComponent:= ReadChoice(TJSONObject(V), 'component', 'local.component', LOOKUP_LOCAL_TABLE,
      [LOOKUP_LOCAL_TABLE, LOOKUP_LOCAL_QUERY], pSettings);
    pSettings.LocalModule:= ReadText(TJSONObject(V), 'module', 'local.module', '', pSettings).Trim;
  end
  else if V <> nil then Warn(pSettings, KEY_PREFIX + 'local: not an object, ignored');
  V:= Child(pLookup, 'layer');
  if V is TJSONObject then ReadLayer(TJSONObject(V), pSettings)
  else if V <> nil then Warn(pSettings, KEY_PREFIX + 'layer: not an object, ignored');
  pSettings.SafeMembers:= ReadList(pLookup, 'safe_members', 'safe_members', nil, pSettings);
  pSettings.UnsafeMembers:= ReadList(pLookup, 'unsafe_members', 'unsafe_members', nil, pSettings);
  pSettings.LoadCommands:= ReadList(pLookup, 'load_commands', 'load_commands', [LOOKUP_DEFAULT_LOAD_COMMAND],
    pSettings);
  pSettings.Loaders:= ReadLoaders(pLookup, pSettings);
end;

function ParseLookupSettings(const pJson: string): TLookupSettings;
var
  Root: TJSONValue;
  V: TJSONValue;
begin
  Result:= DefaultLookupSettings;
  if pJson.Trim = '' then Exit;
  try
    Root:= TJSONObject.ParseJSONValue(pJson);
  except
    on E: Exception do Root:= nil;
  end;
  if Root = nil then
  begin
    Warn(Result, 'drag-lint-project.json does not parse: lookup settings take their defaults');
    Exit;
  end;
  try
    V:= nil;
    if Root is TJSONObject then V:= Child(TJSONObject(Root), 'fieldrepo');
    V:= if V is TJSONObject then Child(TJSONObject(V), 'lookup') else nil;
    if V is TJSONObject then ReadLookupObject(TJSONObject(V), Result)
    else if V <> nil then Warn(Result, LOOKUP_SETTINGS_KEY + ': not an object, ignored');
  finally
    Root.Free;
  end;
end;

function ReadLookupSettings(pSettings: TProjectSettings): TLookupSettings;
var
  Text: string;
begin
  if (pSettings = nil) or (pSettings.ProjectFile = '') or not TFile.Exists(pSettings.ProjectFile) then
    Exit(DefaultLookupSettings);
  try
    Text:= TFile.ReadAllText(pSettings.ProjectFile, TEncoding.UTF8);
  except
    on E: Exception do
    begin
      Result:= DefaultLookupSettings;
      Warn(Result, 'drag-lint-project.json cannot be read (' + E.Message + '): lookup settings take their defaults');
      Exit;
    end;
  end;
  Result:= ParseLookupSettings(Text);
end;

end.
