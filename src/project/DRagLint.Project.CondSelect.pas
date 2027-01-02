unit DRagLint.Project.CondSelect;

// 1.67 COND-SEL (SPEC-COND-INDEX sections 2.1-2.6): the project-copy decision of
// `index --project` / `index --all` (project sections). A library unit is copied
// into the PROJECT index -- indexed there with the project's defines -- only when
// the project's active defines select DIFFERENT code in it than the platform
// library index used. Environment conditionals (compiler / RTL version, platform,
// CPU) never cause a copy: the library for (platform, compiler) was indexed with
// the same built-ins the project starts from, so they cancel out of the delta, and
// IsEnvironmentSymbol drops them anyway.
//
// OUTSIDE the extractor hash surface on purpose (DLT.T4fs1.ExtractorVersionGuard):
// what a copy CONTAINS is decided by the hashed indexer like for any project file;
// this unit only decides WHICH library units join the project's scope.
//
// Owner defaults (spec section 7): only library units REACHABLE from the project's
// uses are considered; a library unit that merely uses a copied unit is not copied;
// a copy is never written by `document` (vendor source).
//
// All .pas source: strict 7-bit ASCII, CRLF line endings, no BOM.

interface

uses
  System.Generics.Collections,
  DRagLint.Preprocess.Types,
  DRagLint.Project.DefineProfile,
  DRagLint.Project.CondSeed,
  DRagLint.Core.Interfaces;

const
  /// <summary>settings.conditionalCopies when the manifest names none. 'auto'
  /// since the reader shadow rule (COND-READ) and the resolve-pass rule
  /// (COND-ORACLE) are both green -- without them a copy answers twice (the
  /// spec 6 gate; COND-READ GO 2026-12-04). 'auto' holds copies only for a
  /// project that resolves against a library (manifest libraryResolve, or an
  /// explicit --library-db; owner ruling OD-4, 2026-12-07); 'on' holds them
  /// always, 'off' never.</summary>
  COND_COPIES_DEFAULT = 'auto';
  /// <summary>schema_meta key of the project index: the inputs of the last
  /// selection (section 2.5). Equal inputs reuse the stored selection.</summary>
  COND_SELECT_STAMP_KEY = 'cond_select_stamp';

type
  /// <summary>settings.conditionalCopies: off = never, auto = only when the
  /// project resolves against a library (TCondSelectInputs.LibraryResolve), on =
  /// always.</summary>
  TCondCopiesMode = (ccmOff, ccmAuto, ccmOn);

  /// <summary>What one run of the stage did.</summary>
  /// <remarks>
  /// Field is the summary token ('copies=1', 'copies=0', 'copies=off',
  /// 'copies=n/a'); Lines the stage's report, unindented, in print order;
  /// CopyPaths every copy the project index holds after the run (the caller adds
  /// them to its in-scope set); Evicted the copies removed (or, on a dry sweep,
  /// that would have been); SetChanged True when the set of copies differs from
  /// the one before the run (one added or one gone) -- the caller then re-derives
  /// EVERY call edge, because the resolve pass answers library lookups from the
  /// copies (LibraryOracle.SetShadow) and an edge of an unchanged project file
  /// can move (COND-ORACLE request).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Project.CondSelect.pas) ?, DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.Project.CondSelect.RunCondSelectStage (DRagLint.Project.CondSelect.pas)</para>
  /// <para>Used in units: DRagLint.CLI.IndexRun, DRagLint.Project.CondSelect</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCondSelectRun = record
    Field     : string        ;
    Lines     : TArray<string>;
    CopyPaths : TArray<string>;
    Evicted   : TArray<string>;
    SetChanged: Boolean       ;
    Seed      : TCondSeedPlan ; // 1.70 LIBSPEED: hand it to SaveCondSeed when the run is complete
  end;

  /// <summary>What one run of the stage compares, besides the index and its indexer.</summary>
  /// <remarks>
  /// Setting = settings.conditionalCopies ('' = COND_COPIES_DEFAULT);
  /// LibraryDbs = the platform library indexes (a manifest may split the library
  /// across sections; a missing file is skipped; none = n/a); Build = the project's
  /// active build; SearchPaths = the closure's search path (a copy's includes);
  /// Scope = the project's in-scope files (never empty: it bounds the eviction);
  /// DryEvict = --no-prune (report the evictions, delete nothing); KeepOthers = another
  /// project section shares this database, so a stored copy this run did not select stays
  /// (project_copies does not say whose it is; --rebuild drops it); LibraryResolve
  /// = the run resolves against a library (the section's libraryResolve key, or an
  /// explicit --library-db) -- 'auto' copies only when it is True (OD-4).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Project.CondSelect.pas) ?, DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas), DRagLint.Project.CondSelect.RunCondSelectStage (DRagLint.Project.CondSelect.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI.IndexRun, DRagLint.Project.CondSelect</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCondSelectInputs = record
    Setting    : string        ;
    LibraryResolve: Boolean    ;
    LibraryDbs : TArray<string>;
    Build      : TActiveBuild  ;
    SearchPaths: TArray<string>;
    Scope      : TArray<string>;
    DryEvict   : Boolean       ;
    KeepOthers : Boolean       ;
    SeedKeyBase: string        ; // 1.70 LIBSPEED: CondSeedPath's AKeyBase; '' = the run neither reads nor writes a seed
    SeedLibraries: TArray<string>; // the library indexes the calls pass binds against (they join the seed's key)
  end;

/// <summary>True for a symbol the compiler or the platform defines: any platform
/// built-in of any known platform, VERnnn, CompilerVersion, RTLVersion*.</summary>
/// <param name="ASymbol">A define name, any case; a '$x' switch name is never one.</param>
/// <returns>True when the symbol can never make a project differ from its library.</returns>
function IsEnvironmentSymbol(const ASymbol: string): Boolean;

/// <summary>The define delta D of section 2.3 step 1: defines in exactly one of
/// the two profiles, numerics whose effective value differs (or that only one
/// side has), and '$x' for each switch whose effective state differs; environment
/// symbols dropped.</summary>
/// <param name="AProject">The project's active profile.</param>
/// <param name="ABase">The platform built-ins the library was indexed with.</param>
/// <returns>Lowercased, deduped, sorted.</returns>
function CondProfileDelta(const AProject, ABase: TDefineProfile): TArray<string>; // dl:ok unused-public-symbol@bf67 -- REVIEWED 2026-12-04 COND-SEL: COND-DOC's divergence line (spec 4.3) restricts this delta to a common unit's header

/// <summary>Runs the stage on a project index after its walk (section 2.3):
/// selects the reachable library units whose active code differs under the
/// project's defines, indexes them into the project index, records them in
/// project_copies and evicts the copies no longer selected.</summary>
/// <param name="AStore">The project index (writable).</param>
/// <param name="AIndexer">The project run's indexer (project profile and include
/// context already set); a copy is indexed through it like any member.</param>
/// <param name="AInputs">The setting, the libraries, the build, the search path,
/// the scope and the dry-sweep flag (TCondSelectInputs).</param>
/// <returns>The run's summary token, report lines, copies and evictions.</returns>
/// <remarks>
/// Not thread-safe; call on the indexing thread after the walk and
/// before the link / resolve stages. Opens the libraries read-only. Every state
/// that cannot compare (no library, an old library, another platform, setting
/// off) holds NO copy: the stage then evicts what an earlier run copied. A
/// library unit with no file_build row (a raw-text fallback such as FastMM4's
/// translated FastMM4Messages.pas, or a pre-1.67 parse) is never copied: a
/// raw-text parse reads every branch under every profile, so a copy would hold
/// the same code; it is named in a NOTE.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas)</para>
/// <para>Calls: CondSeedPath, Default, DRagLint.Core.Interfaces.IIndexer.Drain, DRagLint.Core.Interfaces.IIndexer.IndexFile, DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch, DRagLint.Core.Interfaces.ISymbolStore.EndFileBatch, DRagLint.Core.Interfaces.ISymbolStore.EvictOutOfScopeFiles, DRagLint.Core.Interfaces.ISymbolStore.GetProjectCopies, DRagLint.Core.Interfaces.ISymbolStore.HasProjectCopies, DRagLint.Core.Interfaces.ISymbolStore.PutProjectCopies (+31 more)</para>
/// <para>Returns: Default(TCondSelectRun)</para>
/// <para>Complexity: 29 (cyclomatic, outer body), 198 lines (full implementation)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DRagLint.Core.Interfaces.IIndexer.Drain"/>
/// <seealso cref="DRagLint.Core.Interfaces.IIndexer.IndexFile"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.BeginFileBatch"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.EndFileBatch"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.EvictOutOfScopeFiles"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunCondSelectStage(const AStore: ISymbolStore; const AIndexer: IIndexer;
  const AInputs: TCondSelectInputs): TCondSelectRun;

/// <summary>The hash of a source file as the indexer stores it in files.sha256.</summary>
/// <param name="APath">An existing file.</param>
/// <returns>SHA-256 of the bytes read as ANSI text, in hex.</returns>
function IndexerSha(const APath: string): string;

implementation

uses
  System.SysUtils,
  DRagLint.Sql.WideBind,
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.Math,
  System.StrUtils,
  System.DateUtils,
  System.Generics.Defaults,
  Data.DB,
  FireDAC.Stan.Param,
  FireDAC.Comp.Client,
  DRagLint.Core.Model,
  DRagLint.Core.Encoding,
  DRagLint.Preprocess,
  DRagLint.Preprocess.Decls,
  DRagLint.Preprocess.Expr,
  DRagLint.Preprocess.Profile,
  DRagLint.Storage.SQLite;

const
  STAMP_VERSION   = 'cs3';       // bump when the stamp's inputs change meaning (cs2, 2.2 COPYSEL: content shas, search path; cs3, COPYSEL2: library-walk IF lookup context)
  NOTE_COPIES_MIN = 300;         // spec 2.3 step 6: above this, name the top symbols
  NOTE_TOP_N      = 3;
  SAMPLE_MAX      = 3;
  ROLE_TESTED     = 1;           // file_conditionals.roles bit 1
  PLAT_LIMB       = 'plat=';

type
  TIdSet   = TDictionary<Int64, Boolean>;
  TNameIds = TObjectDictionary<string, TList<Int64>>;  // owns its lists
  TUsesOf  = TObjectDictionary<Int64, TList<string>>;  // owns its lists

  // One library index the stage compares against, with its uses graph by name.
  TLibDb = class
  strict private
    FPath       : string       ;
    FStore      : ISymbolStore ;
    FConn       : TFDConnection;
    FByName     : TNameIds     ; // unit key (file base name) -> file ids
    FByLast     : TNameIds     ; // last dotted segment of a namespaced key -> file ids
    FUsesOf     : TUsesOf      ; // file id -> the unit names its uses clauses name
    FReached    : TIdSet       ;
    FHasIncludes: Boolean      ; // file_includes exists (schema v24+)
    FHasInactiveIncludes: Boolean;  // 1.69 COND-SEL-INACT: file_includes_inactive exists
  public
    constructor Create(const APath: string; const AStore: ISymbolStore);
    destructor Destroy; override;
    // Fills the name maps and the uses lists from the stored rows (SQL, no parsing).
    procedure LoadGraph;
    // The file ids the unit name resolves to here (none: empty).
    function IdsOf(const AName: string): TArray<Int64>;
    property Path       : string        read FPath;
    property Store      : ISymbolStore  read FStore;
    property Conn       : TFDConnection read FConn;
    property UsesOf     : TUsesOf       read FUsesOf;
    property Reached    : TIdSet        read FReached;
    property HasIncludes: Boolean       read FHasIncludes;
    /// <summary>1.69 COND-SEL-INACT: True when the library DB has file_includes_inactive.</summary>
    property HasInactiveIncludes: Boolean read FHasInactiveIncludes;
  end;

  // One candidate's library facts (section 2.2).
  TLibUnit = record
    Lib     : TLibDb;
    Id      : Int64 ;
    Path    : string;
    Sha     : string;
  end;

  // The selection as computed (or reused) before anything is written.
  TSelection = record
    Rows      : TArray<TProjectCopyRow>;
    Reachable : Integer;
    Candidates: Integer;
    Stale     : TArray<string>;
    NoFp      : TArray<string>;
    Stamp     : string;
    Reused    : Boolean;
  end;

function ParseCondCopiesMode(const ASetting: string; out AMode: TCondCopiesMode): Boolean;
var
  S: string;
begin
  S:= LowerCase(Trim(ASetting));
  if S = '' then S:= COND_COPIES_DEFAULT;
  Result:= True;
  if S = 'auto' then AMode:= ccmAuto
  else if S = 'on' then AMode:= ccmOn
  else
  begin
    AMode:= ccmOff;
    Result:= S = 'off';
  end;
end;

function IsAllDigits(const AText: string): Boolean;
begin
  Result:= AText <> '';
  for var C: Char in AText do
    if not CharInSet(C, ['0'..'9']) then Exit(False);
end;

function IsEnvironmentSymbol(const ASymbol: string): Boolean;
var
  S: string;
begin
  S:= LowerCase(Trim(ASymbol));
  if (S = '') or S.StartsWith('$') then Exit(False);
  if (S = 'compilerversion') or S.StartsWith('rtlversion') then Exit(True);
  if S.StartsWith('ver') and IsAllDigits(S.Substring(Length('ver'))) then Exit(True);
  for var Plat: string in KnownPlatforms do
    for var B: string in PlatformBuiltins(Plat) do
      if SameText(B, S) then Exit(True);
  Result:= False;
end;

// The effective (last pair wins) numeric values, lowercased names.
function EffectiveNumerics(const AProfile: TDefineProfile): TDictionary<string, Integer>;
begin
  Result:= TDictionary<string, Integer>.Create;
  for var P: TPair<string, Integer> in AProfile.NumericDefines do
    Result.AddOrSetValue(LowerCase(P.Key), P.Value);
end;

// The effective (last pair wins) switch states, lowercased letters; absent = off.
function EffectiveSwitches(const AProfile: TDefineProfile): TDictionary<string, Boolean>;
begin
  Result:= TDictionary<string, Boolean>.Create;
  for var P: TPair<string, Boolean> in AProfile.Switches do
    Result.AddOrSetValue(LowerCase(P.Key), P.Value);
end;

function CondProfileDelta(const AProject, ABase: TDefineProfile): TArray<string>;
var
  Acc : TDictionary<string, Boolean>;
  PSet : TDictionary<string, Boolean>;
  BSet : TDictionary<string, Boolean>;
  PNum : TDictionary<string, Integer>;
  BNum : TDictionary<string, Integer>;
  PSw  : TDictionary<string, Boolean>;
  BSw  : TDictionary<string, Boolean>;
  Value: Integer;
  State: Boolean;
  List : TList<string>;

  procedure Add(const ASym: string);
  begin
    if not IsEnvironmentSymbol(ASym) then Acc.AddOrSetValue(LowerCase(ASym), True);
  end;

begin
  Acc:= TDictionary<string, Boolean>.Create;
  PSet:= TDictionary<string, Boolean>.Create;
  BSet:= TDictionary<string, Boolean>.Create;
  PNum:= EffectiveNumerics(AProject);
  BNum:= EffectiveNumerics(ABase);
  PSw := EffectiveSwitches(AProject);
  BSw := EffectiveSwitches(ABase);
  List:= TList<string>.Create;
  try
    for var D: string in AProject.Defines do PSet.AddOrSetValue(LowerCase(D), True);
    for var D: string in ABase.Defines do BSet.AddOrSetValue(LowerCase(D), True);
    for var D: string in PSet.Keys do
      if not BSet.ContainsKey(D) then Add(D);
    for var D: string in BSet.Keys do
      if not PSet.ContainsKey(D) then Add(D);
    for var N: string in PNum.Keys do
      if (not BNum.TryGetValue(N, Value)) or (Value <> PNum[N]) then Add(N);
    for var N: string in BNum.Keys do
      if not PNum.ContainsKey(N) then Add(N);
    for var L: string in PSw.Keys do
    begin
      if not BSw.TryGetValue(L, State) then State:= False;
      if State <> PSw[L] then Add('$' + L);
    end;
    for var L: string in BSw.Keys do
      if (not PSw.ContainsKey(L)) and BSw[L] then Add('$' + L);
    List.AddRange(Acc.Keys);
    List.Sort;
    Result:= List.ToArray;
  finally
    List.Free;
    BSw.Free;
    PSw.Free;
    BNum.Free;
    PNum.Free;
    BSet.Free;
    PSet.Free;
    Acc.Free;
  end;
end;

// AProfile with ASym put back to its state in ABase (attribution, section 2.3
// step 4: which delta symbols the difference hangs on).
function ProfileWithBaseSymbol(const AProfile, ABase: TDefineProfile; const ASym: string): TDefineProfile;
var
  Num  : TDictionary<string, Integer>;
  Sw   : TDictionary<string, Boolean>;
  Value: Integer;
  State: Boolean;
begin
  Result:= AProfile;
  if ASym.StartsWith('$') then
  begin
    Sw:= EffectiveSwitches(ABase);
    try
      if not Sw.TryGetValue(ASym.Substring(1), State) then State:= False;
    finally
      Sw.Free;
    end;
    Result.Switches:= Result.Switches + [TPair<string, Boolean>.Create(ASym.Substring(1), State)];
    Exit;
  end;
  Result.Defines:= nil;
  for var D: string in AProfile.Defines do
    if not SameText(D, ASym) then Result.Defines:= Result.Defines + [D];
  for var D: string in ABase.Defines do
    if SameText(D, ASym) then Result.Defines:= Result.Defines + [D];
  Result.NumericDefines:= nil;
  for var P: TPair<string, Integer> in AProfile.NumericDefines do
    if not SameText(P.Key, ASym) then Result.NumericDefines:= Result.NumericDefines + [P];
  Num:= EffectiveNumerics(ABase);
  try
    if Num.TryGetValue(ASym, Value) then
      Result.NumericDefines:= Result.NumericDefines + [TPair<string, Integer>.Create(ASym, Value)];
  finally
    Num.Free;
  end;
end;

type
  { 2.2 COPYSEL2: the used-unit source a library walk evaluates IF names with -- none. A library
    section (smLibrary / smFolderTree) installs no PPUnitSource, so an IF Declared(X) and a used
    unit's constant read "no evidence" there; a project run has the library DB installed as its
    source and reads them for real. Same answers as a nil source (LibraryMissKind). }
  TNoUnitSource = class(TInterfacedObject, IPPUnitSource)
  public
    function LookupInUnit(const AUnit, AName: string; out AValue: TPPValue): TPPNameKind;
    function HasLibraryEvidence: Boolean;
  end;

function TNoUnitSource.LookupInUnit(const AUnit, AName: string; out AValue: TPPValue): TPPNameKind;
begin
  AValue:= Default(TPPValue);
  Result:= pnkUnknown;
end;

function TNoUnitSource.HasLibraryEvidence: Boolean;
begin
  Result:= False;
end;

// The active-code fingerprint the LIBRARY walk would store for APath under AProfile: the same
// transcoding and preprocess options as TIndexer.IndexFileBody, and the library walk's IF lookup
// context (no used-unit source, see TNoUnitSource). Comparing it with the library's stored fp is
// then a comparison of the define profiles alone. 2.2 COPYSEL2 (F1): with the project run's
// source installed, 5 of 108 Loader candidates (System.Classes, System.Variants, Spring,
// Spring.Comparers, Spring.Collections.Lists -- all with an IF Declared() or a used unit's
// constant) never matched their library fp and were copied for no define reason.
// '' when the preprocess raises (the indexer would fall back to the raw text).
// Runs on the stage's own thread; the thread source is reset to nil (= the global one) after.
function ActiveFpOf(const APath: string; const AProfile: TDefineProfile; const ASearchPaths: TArray<string>): string;
var
  Opts: TPPOptions;
  Rep : TPPReport;
begin
  var NoSrc: IPPUnitSource:= TNoUnitSource.Create;
  PPSetThreadUnitSource(NoSrc);
  try
    try
      Opts:= TPPOptionsDefault;
      Opts.Profile    := AProfile;
      Opts.IncludeMode:= 'defines-only';
      Opts.BaseDir    := TPath.GetDirectoryName(APath);
      Opts.SearchPaths:= ASearchPaths;
      PreprocessReport(EnsureUtf8Bytes(TSourceFile.ReadAllBytes(APath), APath), Opts, Rep);
      Result:= Rep.ActiveFp;
    except
      on E: Exception do Result:= ''; // '' IS the answer ("not comparable"): the caller names the unit in a NOTE
    end;
  finally
    PPSetThreadUnitSource(nil);
  end;
end;

// The sha the indexer stores in files.sha256 (raw bytes, ANSI view).
function IndexerSha(const APath: string): string;
begin
  Result:= TSourcePage.Stamp(TSourceFile.ReadAllBytes(APath));
end;

function UnitKeyOf(const APath: string): string;
begin
  Result:= LowerCase(TPath.GetFileNameWithoutExtension(APath));
end;

function LastSegment(const AName: string): string;
begin
  Result:= AName;
  var Dot: Integer:= AName.LastIndexOf('.');
  if Dot >= 0 then Result:= AName.Substring(Dot + 1);
end;

procedure AddToMap(AMap: TNameIds; const AKey: string; AId: Int64);
var
  L: TList<Int64>;
begin
  if not AMap.TryGetValue(AKey, L) then
  begin
    L:= TList<Int64>.Create;
    AMap.Add(AKey, L);
  end;
  L.Add(AId);
end;

{ TLibDb }

constructor TLibDb.Create(const APath: string; const AStore: ISymbolStore);
begin
  inherited Create;
  FPath   := APath;
  FStore  := AStore;
  FConn   := (AStore as TSQLiteSymbolStore).GetConnection;
  FByName := TNameIds.Create([doOwnsValues]);
  FByLast := TNameIds.Create([doOwnsValues]);
  FUsesOf := TUsesOf.Create([doOwnsValues]);
  FReached:= TIdSet.Create;
end;

destructor TLibDb.Destroy;
begin
  FReached.Free;
  FUsesOf.Free;
  FByLast.Free;
  FByName.Free;
  inherited;
end;

procedure TLibDb.LoadGraph;
const
  PAS_FILES    = 'SELECT id, path FROM files WHERE lower(path) LIKE ''%.pas''';
  ALL_USES     = 'SELECT file_id, lower(unit_name) FROM unit_uses';
  HAS_INCLUDES = 'SELECT COUNT(*) FROM sqlite_master WHERE type = ''table'' AND name = :t';
var
  Q: TFDQuery;
  L: TList<string>;
begin
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= PAS_FILES;
    Q.Open;
    while not Q.Eof do
    begin
      var Key: string:= UnitKeyOf(Q.Fields[1].AsString);
      AddToMap(FByName, Key, Q.Fields[0].AsLargeInt);
      if Key.Contains('.') then AddToMap(FByLast, LastSegment(Key), Q.Fields[0].AsLargeInt);
      Q.Next;
    end;
    Q.Close;
    Q.SQL.Text:= ALL_USES;
    Q.Open;
    while not Q.Eof do
    begin
      if not FUsesOf.TryGetValue(Q.Fields[0].AsLargeInt, L) then
      begin
        L:= TList<string>.Create;
        FUsesOf.Add(Q.Fields[0].AsLargeInt, L);
      end;
      L.Add(Q.Fields[1].AsString);
      Q.Next;
    end;
    Q.Close;
    Q.SQL.Text:= HAS_INCLUDES;
    BindText(Q.ParamByName('t'), 'file_includes');
    Q.Open;
    FHasIncludes:= Q.Fields[0].AsInteger > 0;
    Q.Close;
    BindText(Q.ParamByName('t'), 'file_includes_inactive');
    Q.Open;
    FHasInactiveIncludes:= Q.Fields[0].AsInteger > 0;
  finally
    Q.Free;
  end;
end;

function TLibDb.IdsOf(const AName: string): TArray<Int64>;
var
  Hits: TList<Int64>;
begin
  Result:= nil;
  if FByName.TryGetValue(AName, Hits) then Exit(Hits.ToArray);
  // An unqualified name (SysUtils) reaches the namespaced unit (System.SysUtils).
  if (not AName.Contains('.')) and FByLast.TryGetValue(AName, Hits) then Result:= Hits.ToArray;
end;

// Section 2.3 step 2, seeds: the unit names the project's own files use (copies
// excluded, so the seed list does not depend on the previous selection), minus
// the names of the project's own units (a project unit shadows a library one).
function ProjectSeeds(AConn: TFDConnection): TArray<string>;
const
  OWN_FILES = 'SELECT path FROM files WHERE id NOT IN (SELECT file_id FROM project_copies)';
  OWN_USES  = 'SELECT DISTINCT lower(unit_name) FROM unit_uses WHERE file_id NOT IN (SELECT file_id FROM project_copies)';
var
  Q    : TFDQuery;
  Own  : TDictionary<string, Boolean>;
  Names: TList<string>;
  Seen : TDictionary<string, Boolean>;
begin
  Own  := TDictionary<string, Boolean>.Create;
  Seen := TDictionary<string, Boolean>.Create;
  Names:= TList<string>.Create;
  Q    := TFDQuery.Create(nil);
  try
    Q.Connection:= AConn;
    Q.SQL.Text:= OWN_FILES;
    Q.Open;
    while not Q.Eof do
    begin
      Own.AddOrSetValue(UnitKeyOf(Q.Fields[0].AsString), True);
      Q.Next;
    end;
    Q.Close;
    Q.SQL.Text:= OWN_USES;
    Q.Open;
    while not Q.Eof do
    begin
      var N: string:= Q.Fields[0].AsString;
      if (N <> '') and (not Own.ContainsKey(N)) and (not Own.ContainsKey(LastSegment(N))) and Seen.TryAdd(N, True) then
        Names.Add(N);
      Q.Next;
    end;
    Names.Sort;
    Result:= Names.ToArray;
  finally
    Q.Free;
    Names.Free;
    Seen.Free;
    Own.Free;
  end;
end;

// Section 2.3 step 2: marks, in every library, the units reachable from ASeeds
// through the libraries' stored uses rows, by unit name (a vendor library's unit
// that uses an RTL unit reaches it across indexes). Returns the reached count.
function MarkReachable(const ALibs: TObjectList<TLibDb>; const ASeeds: TArray<string>): Integer;
var
  Names: TQueue<string>;
  Seen : TDictionary<string, Boolean>;
  L    : TList<string>;
begin
  Result:= 0;
  Names:= TQueue<string>.Create;
  Seen := TDictionary<string, Boolean>.Create;
  try
    for var S: string in ASeeds do
      if Seen.TryAdd(S, True) then Names.Enqueue(S);
    while Names.Count > 0 do
    begin
      var N: string:= Names.Dequeue;
      for var Lib: TLibDb in ALibs do
        for var Id: Int64 in Lib.IdsOf(N) do
          if Lib.Reached.TryAdd(Id, True) then
          begin
            Inc(Result);
            if Lib.UsesOf.TryGetValue(Id, L) then
              for var U: string in L do
                if Seen.TryAdd(U, True) then Names.Enqueue(U);
          end;
    end;
  finally
    Seen.Free;
    Names.Free;
  end;
end;

// Section 2.3 step 3: the library units whose header TESTS a symbol of ADelta.
function PrefilterIds(ALib: TFDConnection; const ADelta: TArray<string>): TIdSet;
const
  TESTED_BY_SYMBOL = 'SELECT file_id FROM file_conditionals WHERE symbol = :s AND (roles & :r) <> 0';
var
  Q: TFDQuery;
begin
  Result:= TIdSet.Create;
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= ALib;
    Q.SQL.Text:= TESTED_BY_SYMBOL; // one indexed probe per delta symbol (idx_file_conditionals_symbol)
    for var S: string in ADelta do
    begin
      Q.ParamByName('s').AsWideString:= S;
      Q.ParamByName('r').AsInteger:= ROLE_TESTED;
      Q.Open; // dl:ok query-in-loop@225d -- REVIEWED 2026-12-04 COND-SEL: one indexed probe per delta symbol (a handful), not per row; an IN list would splice the names into the SQL text
      while not Q.Eof do
      begin
        Result.AddOrSetValue(Q.Fields[0].AsLargeInt, True);
        Q.Next;
      end;
      Q.Close;
    end;
  finally
    Q.Free;
  end;
end;

function LibUnitOf(ALib: TLibDb; AId: Int64): TLibUnit;
const
  FILE_ROW = 'SELECT path, sha256 FROM files WHERE id = :id';
var
  Q: TFDQuery;
begin
  Result:= Default(TLibUnit);
  Result.Lib:= ALib;
  Result.Id := AId;
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= ALib.Conn;
    Q.SQL.Text:= FILE_ROW;
    Q.ParamByName('id').AsLargeInt:= AId;
    Q.Open;
    if Q.IsEmpty then Exit;
    Result.Path    := Q.Fields[0].AsString;
    Result.Sha     := Q.Fields[1].AsString;
  finally
    Q.Free;
  end;
end;

// The include files the library's parse of AUnit read (file_includes; 1.69 COND-SEL-INACT: and
// the ones it only scanned through an inactive branch, file_includes_inactive), sorted; nil on a
// library without file_includes (pre-1.49).
function LibraryIncludesOf(const AUnit: TLibUnit): TArray<string>;
const
  INCLUDES_OF = 'SELECT DISTINCT inc_path FROM file_includes WHERE file_id = :id ORDER BY inc_path';
  WITH_INACT  = 'SELECT inc_path FROM file_includes WHERE file_id = :id ' +
    'UNION SELECT inc_path FROM file_includes_inactive WHERE file_id = :id ORDER BY inc_path';
var
  Q: TFDQuery;
begin
  Result:= nil;
  if not AUnit.Lib.HasIncludes then Exit;
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= AUnit.Lib.Conn;
    Q.SQL.Text:= if AUnit.Lib.HasInactiveIncludes then WITH_INACT else INCLUDES_OF;
    Q.ParamByName('id').AsLargeInt:= AUnit.Id;
    Q.Open;
    while not Q.Eof do
    begin
      Result:= Result + [Q.Fields[0].AsString];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

// The sha256 the library stored for APath (files.sha256), when the library indexed the file
// itself; False when it has no files row for it (an include outside every library root).
function LibraryShaOf(ALib: TLibDb; const APath: string; out ASha: string): Boolean;
const
  SHA_OF = 'SELECT sha256 FROM files WHERE path = :p COLLATE NOCASE';
var
  Q: TFDQuery;
begin
  ASha:= '';
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= ALib.Conn;
    Q.SQL.Text:= SHA_OF;
    Q.ParamByName('p').AsWideString:= APath;
    Q.Open;
    Result:= not Q.IsEmpty;
    if Result then ASha:= Q.Fields[0].AsString;
  finally
    Q.Free;
  end;
end;

// Section 2.2 + REQUESTS (COND-EXT): the library's fingerprint is comparable only
// while the unit's bytes AND every include its library parse read are unchanged.
// 2.2 COPYSEL: decided by CONTENT, never by file times (owner 2026-12-21): the unit's
// bytes against files.sha256, each include's bytes against the library's files row
// for it. An include the library holds no row for has no stored content to compare;
// it counts as current (a copy of a unit is indexed from its current bytes anyway).
// Was: any include newer than files.parsed_at -> 'stale' -> not copied, so a tool that
// only touched the includes (a build, a copy, a checkout) changed the copy set.
function LibraryUnitIsCurrent(const AUnit: TLibUnit): Boolean;
var
  LibSha: string;
begin
  if (AUnit.Path = '') or not TFile.Exists(AUnit.Path) then Exit(False);
  if not SameText(IndexerSha(AUnit.Path), AUnit.Sha) then Exit(False);
  for var Inc_: string in LibraryIncludesOf(AUnit) do
  begin
    if not TFile.Exists(Inc_) then Exit(False);
    if LibraryShaOf(AUnit.Lib, Inc_, LibSha) and not SameText(IndexerSha(Inc_), LibSha) then Exit(False);
  end;
  Result:= True;
end;

// The stamp's per-candidate limb: the bytes the comparison depends on, by CONTENT
// (2.2 COPYSEL: a touched file must not change the stamp, an edited one must).
function CandidateStampLimb(const AUnit: TLibUnit): string;
begin
  Result:= LowerCase(AUnit.Path) + '@' + (if TFile.Exists(AUnit.Path) then IndexerSha(AUnit.Path) else '-') + '/' + AUnit.Sha;
  for var Inc_: string in LibraryIncludesOf(AUnit) do
    Result:= Result + '+' + LowerCase(Inc_) + '@' + (if TFile.Exists(Inc_) then IndexerSha(Inc_) else '-');
end;

function PlatformOfFingerprint(const AFingerprint: string): string;
begin
  Result:= '';
  for var Limb: string in AFingerprint.Split([';']) do
    if Limb.StartsWith(PLAT_LIMB) then Exit(Limb.Substring(Length(PLAT_LIMB)));
end;

function JoinSample(const AItems: TArray<string>): string;
begin
  Result:= string.Join(', ', Copy(AItems, 0, SAMPLE_MAX));
  if Length(AItems) > SAMPLE_MAX then Result:= Result + Format(' (+%d more)', [Length(AItems) - SAMPLE_MAX]);
end;

// The NOTE above NOTE_COPIES_MIN copies: the symbols that copied the most units.
function TopSymbols(const ARows: TArray<TProjectCopyRow>): string;
var
  Count: TDictionary<string, Integer>;
  Pairs: TList<TPair<string, Integer>>;
  N    : Integer;
begin
  Count:= TDictionary<string, Integer>.Create;
  Pairs:= TList<TPair<string, Integer>>.Create;
  try
    for var R: TProjectCopyRow in ARows do
      for var S: string in R.Symbols.Split([';']) do
        if S <> '' then
        begin
          if not Count.TryGetValue(S, N) then N:= 0;
          Count.AddOrSetValue(S, N + 1);
        end;
    Pairs.AddRange(Count.ToArray);
    Pairs.Sort(TComparer<TPair<string, Integer>>.Construct(
      function(const A, B: TPair<string, Integer>): Integer
      begin
        Result:= B.Value - A.Value;
        if Result = 0 then Result:= CompareText(A.Key, B.Key);
      end));
    var Top: TArray<string>:= nil;
    for var I: Integer:= 0 to Min(Pairs.Count, NOTE_TOP_N) - 1 do
      Top:= Top + [Format('%s (%d units)', [Pairs[I].Key, Pairs[I].Value])];
    Result:= string.Join(', ', Top);
  finally
    Pairs.Free;
    Count.Free;
  end;
end;

// Section 2.3 step 4 for one candidate: the copy row when the project's active
// code differs from the library's (Path = '' otherwise); AState says why not.
function CompareCandidate(const AUnit: TLibUnit; const ABuild: TActiveBuild; const ABase: TDefineProfile;
  const ADelta, ASearchPaths: TArray<string>; out AState: string): TProjectCopyRow;
var
  Digest, LibFp: string;
begin
  Result:= Default(TProjectCopyRow);
  AState:= '';
  if (not AUnit.Lib.Store.GetFileBuild(AUnit.Id, Digest, LibFp)) or (Digest <> '') or (LibFp = '') then
    Exit(Result) // AState '' + no row: the caller files it under no-fp
  else if not LibraryUnitIsCurrent(AUnit) then
  begin
    AState:= 'stale';
    Exit;
  end;
  var ProjFp: string:= ActiveFpOf(AUnit.Path, ABuild.Profile, ASearchPaths);
  if ProjFp = '' then Exit; // not comparable: no-fp
  AState:= 'same';
  if SameText(ProjFp, LibFp) then Exit;
  AState:= 'copy';
  // Attribution: the tested delta symbols the difference hangs on.
  var Tested: TArray<string>:= nil;
  for var C: TFileConditionalRow in AUnit.Lib.Store.GetFileConditionals(AUnit.Id) do
    if ((C.Roles and ROLE_TESTED) <> 0) and MatchText(C.Symbol, ADelta) then Tested:= Tested + [C.Symbol];
  var Made: TArray<string>:= nil;
  for var S: string in Tested do
    if not SameText(ActiveFpOf(AUnit.Path, ProfileWithBaseSymbol(ABuild.Profile, ABase, S), ASearchPaths), ProjFp) then
      Made:= Made + [S];
  if Length(Made) = 0 then Made:= Tested; // they differ only together: name every tested one
  Result.Path        := AUnit.Path;
  Result.LibraryDb   := AUnit.Lib.Path;
  Result.LibraryFp   := LibFp;
  Result.Symbols     := string.Join(';', Made);
  Result.CopiedAtUnix:= DateTimeToUnix(Now, False);
end;

{ 2.1 IDXDIFF: the stored stamp names the selection AND the number of project_copies rows it wrote.
  Those rows go with their files rows (ON DELETE CASCADE): `--rebuild` clears every file, eviction and
  prune drop single ones, while the stamp in schema_meta stays. Reusing the stamp then reused an
  EMPTY selection -- a rebuild over an existing index said "copies=0 (unchanged since the last run)"
  where a fresh path selects 9. With the count in the stamp, a lost row forces the comparison. }
function StoredCopyStamp(const AStamp: string; ACount: Integer): string;
begin
  Result:= if AStamp = '' then '' else AStamp + '/' + IntToStr(ACount);
end;

// Section 2.3 steps 2-4 (or the stored selection when the stamp and the stored row count match, 2.5).
function SelectCopies(AProj: TFDConnection; const AProjStore: ISymbolStore; const ALibs: TObjectList<TLibDb>;
  const ABuild: TActiveBuild; const ADelta, ASearchPaths: TArray<string>;
  const APrev: TArray<TProjectCopyRow>): TSelection;
var
  Seeds   : TArray<string>;
  Cands   : TList<TLibUnit>;
  StampSrc: TStringBuilder;
  Base    : TDefineProfile;
  State   : string;
begin
  Result:= Default(TSelection);
  Seeds:= ProjectSeeds(AProj);
  Result.Reachable:= MarkReachable(ALibs, Seeds);
  Cands   := TList<TLibUnit>.Create;
  StampSrc:= TStringBuilder.Create;
  try
    StampSrc.Append(STAMP_VERSION).Append('|').Append(ABuild.Digest).Append('|').Append(LowerCase(ABuild.Platform))
      .Append('|').Append(string.Join(';', ADelta)).Append('|').Append(string.Join(';', Seeds))
      .Append('|').Append(LowerCase(string.Join(';', ASearchPaths))); // 2.2 COPYSEL: the copies' includes resolve on it
    for var Lib: TLibDb in ALibs do
    begin
      StampSrc.Append('|').Append(LowerCase(Lib.Path)).Append('#').Append(Lib.Store.GetMetaValue('indexer_fingerprint'))
        .Append('#').Append(Lib.Store.GetMetaValue('indexed_at_unix'));
      var Pre: TIdSet:= PrefilterIds(Lib.Conn, ADelta);
      try
        for var Id: Int64 in Pre.Keys do
          if Lib.Reached.ContainsKey(Id) then Cands.Add(LibUnitOf(Lib, Id));
      finally
        Pre.Free;
      end;
    end;
    Cands.Sort(TComparer<TLibUnit>.Construct(
      function(const A, B: TLibUnit): Integer
      begin
        Result:= CompareText(A.Path, B.Path);
      end));
    Result.Candidates:= Cands.Count;
    for var U: TLibUnit in Cands do StampSrc.Append('|').Append(CandidateStampLimb(U));
    Result.Stamp:= THashSHA1.GetHashString(StampSrc.ToString);
    if StoredCopyStamp(Result.Stamp, Length(APrev)) = AProjStore.GetMetaValue(COND_SELECT_STAMP_KEY) then
    begin
      Result.Reused:= True;
      for var R: TProjectCopyRow in APrev do
        if TFile.Exists(R.Path) then Result.Rows:= Result.Rows + [R];
      Exit;
    end;
    Base:= BuiltinsProfile(ABuild.Platform);
    for var U: TLibUnit in Cands do
    begin
      var Row: TProjectCopyRow:= CompareCandidate(U, ABuild, Base, ADelta, ASearchPaths, State);
      if Row.Path <> '' then Result.Rows:= Result.Rows + [Row]
      else if State = 'stale' then Result.Stale:= Result.Stale + [U.Path]
      else if State = '' then Result.NoFp:= Result.NoFp + [U.Path];
    end;
  finally
    StampSrc.Free;
    Cands.Free;
  end;
end;

// True when both row lists name the same files (case-insensitive, order-free).
function SamePathSet(const A, B: TArray<TProjectCopyRow>): Boolean;
var
  Paths: TDictionary<string, Boolean>;
begin
  Paths:= TDictionary<string, Boolean>.Create;
  try
    for var R: TProjectCopyRow in A do Paths.AddOrSetValue(LowerCase(R.Path), True);
    Result:= Paths.Count = Length(B);
    if Result then
      for var R: TProjectCopyRow in B do
        if not Paths.ContainsKey(LowerCase(R.Path)) then Exit(False);
  finally
    Paths.Free;
  end;
end;

// 1.70 LIBSPEED: what the calls pass adds to EVERY file's view, a copy's included (TCallResolver.FileUsesUnits):
// the uses of the project's .dpr files, in order, and the project's unit scope names. A project unit no library
// has a unit for can name no library unit and is left out, so two projects that differ in their own units only
// have one view.
function ProgramView(const AStore: ISymbolStore; ALibs: TObjectList<TLibDb>): string;
var
  Q  : TFDQuery;
  Own: TDictionary<string, Boolean>;

  function LibraryHas(const AName: string): Boolean;
  begin
    for var Lib: TLibDb in ALibs do
      if (Length(Lib.IdsOf(AName)) > 0) or (Length(Lib.IdsOf(LastSegment(AName))) > 0) then Exit(True);
    Result:= False;
  end;

begin
  Result:= '';
  Own:= TDictionary<string, Boolean>.Create;
  Q  := TFDQuery.Create(nil);
  try
    Q.Connection:= (AStore as TSQLiteSymbolStore).GetConnection;
    Q.Open('SELECT path FROM files WHERE lower(path) LIKE ''%.pas''');
    while not Q.Eof do
    begin
      Own.AddOrSetValue(UnitKeyOf(Q.Fields[0].AsString), True);
      Q.Next;
    end;
    Q.Close;
    Q.Open('SELECT lower(u.unit_name) FROM unit_uses u JOIN files f ON f.id = u.file_id WHERE lower(f.path) LIKE ''%.dpr'' ORDER BY u.id');
    while not Q.Eof do
    begin
      var Nm: string:= Q.Fields[0].AsString;
      if not Own.ContainsKey(Nm) or LibraryHas(Nm) then Result:= Result + Nm + ';';
      Q.Next;
    end;
    Q.Close;
    Result:= Result + '|';
    for var V: string in AStore.GetProjectSettings('DCC_Namespace') do Result:= Result + LowerCase(V) + ';';
  finally
    Q.Free;
    Own.Free;
  end;
end;

// 1.70 LIBSPEED: True when no type and no unit the project declares can be what a copy's ref names. A copy
// sees its own text and the library units its uses reach, nothing else, so the question is asked of exactly
// those: the names written in the copies, the types the reached units declare, the units they use.
function ProjectNamesClear(const AStore: ISymbolStore; ALibs: TObjectList<TLibDb>; const ACopies: TArray<string>): Boolean;
const
  TYPE_NAME_KINDS: TSymbolKindFilter = [skClass, skInterface, skRecord, skEnum, skTypeAlias, skForm, skClassRef];
  IN_COPIES = '(SELECT file_id FROM temp.dl_seed_copies)';
  OWN_TYPES = 'SELECT DISTINCT lower(t.name) FROM symbols t WHERE t.file_id NOT IN ' + IN_COPIES +
              ' AND t.kind IN (''class'', ''interface'', ''record'', ''enum'', ''type'', ''form'', ''classref'')';
  NAMED_IN_COPIES = 'SELECT 1 FROM refs WHERE name_text = :n COLLATE NOCASE AND file_id IN ' + IN_COPIES +
                    ' UNION ALL SELECT 1 FROM symbols WHERE name = :n COLLATE NOCASE AND file_id IN ' + IN_COPIES + ' LIMIT 1';
  OWN_UNITS = 'SELECT path FROM files WHERE id NOT IN ' + IN_COPIES + ' AND lower(path) LIKE ''%.pas''';
var
  Q       : TFDQuery;
  Types   : TList<string>;
  Units   : TDictionary<string, Boolean>; // the project's unit keys and their last segments
  Names   : TDictionary<string, Boolean>; // unit names still to look up / looked up
  Queue   : TQueue<string>;

  procedure Enqueue(const AName: string);
  begin
    if not Names.TryAdd(AName, True) then Exit;
    Queue.Enqueue(AName);
  end;

begin
  Result:= False;
  Q    := TFDQuery.Create(nil);
  Types:= TList<string>.Create;
  Units:= TDictionary<string, Boolean>.Create;
  Names:= TDictionary<string, Boolean>.Create;
  Queue:= TQueue<string>.Create;
  try
    Q.Connection:= (AStore as TSQLiteSymbolStore).GetConnection;
    Q.Connection.ExecSQL('CREATE TEMP TABLE IF NOT EXISTS dl_seed_copies (file_id INTEGER PRIMARY KEY)');
    Q.Connection.ExecSQL('DELETE FROM temp.dl_seed_copies WHERE file_id > 0');
    for var P: string in ACopies do
      ExecWide(Q.Connection, 'INSERT OR IGNORE INTO temp.dl_seed_copies (file_id) SELECT id FROM files WHERE path = ?', [P]);
    { a project type the copies' text names, or share a name with }
    Q.Open(OWN_TYPES);
    while not Q.Eof do
    begin
      Types.Add(Q.Fields[0].AsString);
      Q.Next;
    end;
    Q.Close;
    Q.SQL.Text:= NAMED_IN_COPIES;
    var PName: TFDParam:= Q.ParamByName('n');
    for var T: string in Types do
    begin
      PName.AsWideString:= T;
      Q.Open;  // dl:ok query-in-loop@225d -- REVIEWED 2026-12-16 LIBSPEED: one indexed probe per type the project declares, and only on a new index
      var Hit: Boolean:= not Q.IsEmpty;
      Q.Close;
      if Hit then Exit;
    end;
    { the units the copies reach, by the library's uses graph }
    Q.Open(OWN_UNITS);
    while not Q.Eof do
    begin
      var Key: string:= UnitKeyOf(Q.Fields[0].AsString);
      Units.AddOrSetValue(Key, True);
      Units.AddOrSetValue(LastSegment(Key), True);
      Q.Next;
    end;
    for var P: string in ACopies do Enqueue(UnitKeyOf(P));
    Enqueue('system');
    Enqueue('sysinit');
    var Reached: TArray<TIdSet>:= nil;
    for var Lib: TLibDb in ALibs do Reached:= Reached + [TIdSet.Create];
    try
      while Queue.Count > 0 do
      begin
        var Nm: string:= Queue.Dequeue;
        if Units.ContainsKey(Nm) then Exit; { the project declares a unit this closure uses }
        for var I: Integer:= 0 to ALibs.Count - 1 do
          for var Id: Int64 in ALibs[I].IdsOf(Nm) do
          begin
            if not Reached[I].TryAdd(Id, True) then Continue;
            var Used: TList<string>;
            if ALibs[I].UsesOf.TryGetValue(Id, Used) then
              for var U: string in Used do Enqueue(U);
          end;
      end;
      for var I: Integer:= 0 to ALibs.Count - 1 do
        for var T: string in Types do
          for var S: TSymbol in ALibs[I].Store.FindSymbolsByNameOfKinds(T, TYPE_NAME_KINDS) do
            if Reached[I].ContainsKey(S.FileId) then Exit;
    finally
      for var R: TIdSet in Reached do R.Free;
    end;
    Result:= True;
  finally
    Queue.Free;
    Names.Free;
    Units.Free;
    Types.Free;
    Q.Free;
  end;
end;

function RunCondSelectStage(const AStore: ISymbolStore; const AIndexer: IIndexer;
  const AInputs: TCondSelectInputs): TCondSelectRun;
var
  Mode  : TCondCopiesMode;
  Prev  : TArray<TProjectCopyRow>;
  Sel   : TSelection;
  Libs  : TObjectList<TLibDb>;
  Keep  : TDictionary<string, Boolean>;
  Reason: string;
  Skipped: TArray<string>;
  Delta : TArray<string>;
  Rows  : TArray<TProjectCopyRow>;

  procedure Say(const ALine: string);
  begin
    Result.Lines:= Result.Lines + [ALine];
  end;

  // 1.70 LIBSPEED: a new index takes the copies' rows from a seed instead of parsing them.
  procedure TakeSeed;
  var
    Names: TArray<string>;
    First: Int64;
    Why  : string;
  begin
    if (AInputs.SeedKeyBase = '') or (Length(Prev) > 0) then Exit;
    var Paths: TArray<string>:= nil;
    for var R: TProjectCopyRow in Sel.Rows do Paths:= Paths + [R.Path];
    Result.Seed.CopyPaths  := Paths;
    Result.Seed.SearchPaths:= AInputs.SearchPaths;
    Result.Seed.Path     := CondSeedPath(AInputs.SeedKeyBase + '|' + ProgramView(AStore, Libs), AInputs.LibraryDbs + AInputs.SeedLibraries, Paths);
    if LoadCondSeed(AStore, Result.Seed, Names, First, Why) then
    begin
      Result.Seed.Clear  := ProjectNamesClear(AStore, Libs, Paths);
      Result.Seed.Adopted:= Result.Seed.Clear and
        (AStore as TSQLiteSymbolStore).AdoptResolvedRows(First, First + High(Paths), Names);
      Say('cond-seed: the copies'' rows come from ' + Result.Seed.Path +
        (if Result.Seed.Adopted then '' else ' (parse only: a project type or unit may reach them, every call is resolved again)'));
    end
    else if Why <> '' then Say('cond-seed: not used (' + Why + ')');
  end;

  // Opens the comparable libraries; the others are named in Skipped.
  procedure OpenLibraries;
  var
    Store: ISymbolStore;
  begin
    for var Db: string in AInputs.LibraryDbs do
    begin
      if (Db = '') or not TFile.Exists(Db) then Continue;
      try
        Store:= TSQLiteSymbolStore.CreateReadable(Db, {AReadOnly=}True); // dl:ok query-in-loop@054f -- REVIEWED 2026-12-04 COND-SEL: one open per library index of the manifest (1-3), not per row
      except
        on E: Exception do
        begin
          Skipped:= Skipped + [Format('%s unreadable (%s)', [Db, E.Message])];
          Continue;
        end;
      end;
      var LibPlat: string:= PlatformOfFingerprint(Store.GetMetaValue('indexer_fingerprint'));
      if not Store.HasCondFacts then
        Skipped:= Skipped + [Format('%s has no conditional header (indexed before 1.67)', [Db])]
      else if (LibPlat <> '') and not SameText(LibPlat, AInputs.Build.Platform) then
        Skipped:= Skipped + [Format('%s is a %s index, the project builds %s', [Db, LibPlat, AInputs.Build.Platform])]
      else
        Libs.Add(TLibDb.Create(Db, Store));
    end;
  end;

begin
  Result:= Default(TCondSelectRun);
  if not AStore.HasProjectCopies then
  begin
    Result.Field:= 'copies=n/a';
    Say('cond-select: copies=n/a (this index has no project_copies table)');
    Exit;
  end;
  if not ParseCondCopiesMode(AInputs.Setting, Mode) then
    Say(Format('NOTE: cond-select: settings.conditionalCopies = "%s" is neither "auto", "on" nor "off"; taken as "off".', [AInputs.Setting]));
  Prev   := AStore.GetProjectCopies;
  Sel    := Default(TSelection);
  Reason := '';
  Skipped:= nil;
  Delta  := nil;
  Rows   := nil;
  Libs   := TObjectList<TLibDb>.Create(True);
  Keep   := TDictionary<string, Boolean>.Create;
  try
    if Mode = ccmOff then
      Reason:= 'settings.conditionalCopies = off'
    else if (Mode = ccmAuto) and not AInputs.LibraryResolve then
    begin
      Mode  := ccmOff; { OD-4: auto holds copies only where the resolve pass binds against a library }
      Reason:= 'settings.conditionalCopies = auto and the project does not resolve against a library (no libraryResolve, no --library-db)';
    end
    else
    begin
      OpenLibraries;
      if Libs.Count = 0 then
        Reason:= if Length(Skipped) > 0 then 'library ' + string.Join('; ', Skipped) else 'no platform library index'
      else
      begin
        Delta:= CondProfileDelta(AInputs.Build.Profile, BuiltinsProfile(AInputs.Build.Platform));
        if Length(Delta) > 0 then
        begin
          for var Lib: TLibDb in Libs do Lib.LoadGraph;
          Sel:= SelectCopies((AStore as TSQLiteSymbolStore).GetConnection, AStore, Libs, AInputs.Build, Delta, AInputs.SearchPaths, Prev);
        end;
      end;
    end;

    // Index the selected copies like any project member (project profile, include context).
    if Length(Sel.Rows) > 0 then TakeSeed;
    if Result.Seed.Loaded then
      for var R: TProjectCopyRow in Sel.Rows do
      begin
        Keep.AddOrSetValue(LowerCase(R.Path), True);
        Result.CopyPaths:= Result.CopyPaths + [R.Path];
        Rows:= Rows + [R];
      end
    else if Length(Sel.Rows) > 0 then
    begin
      AStore.BeginFileBatch;
      AIndexer.SetLibraryFiles(True); { 2.14: their parse errors are not the project's }
      try
        for var R: TProjectCopyRow in Sel.Rows do
          try
            AIndexer.IndexFile(R.Path);
            AIndexer.Drain; { 1.71 PARWALK: stored now, so a failure is this file's SKIP (a few copies: no gain to lose) }
            Keep.AddOrSetValue(LowerCase(R.Path), True);
            Result.CopyPaths:= Result.CopyPaths + [R.Path];
            Rows:= Rows + [R];
          except
            on E: Exception do Say(Format('  SKIP copy %s: %s: %s', [R.Path, E.ClassName, E.Message]));
          end;
      finally
        AIndexer.SetLibraryFiles(False);
        AStore.EndFileBatch;
      end;
    end;
    // Explicit eviction (step 5): a library path lies outside the project's eviction roots.
    var Gone: TArray<string>:= nil;
    for var R: TProjectCopyRow in Prev do
      if not Keep.ContainsKey(LowerCase(R.Path)) then
        if AInputs.KeepOthers then // 2.6 INDEXTAIL26-2: it may be the copy of another project on this database
        begin
          Rows:= Rows + [R];
          Result.CopyPaths:= Result.CopyPaths + [R.Path];
        end
        else Gone:= Gone + [R.Path];
    if Length(Gone) > 0 then
      Result.Evicted:= AStore.EvictOutOfScopeFiles(Gone, AInputs.Scope + Result.CopyPaths, AInputs.DryEvict);
    if AInputs.DryEvict then // nothing was deleted: the rows the dry sweep spared stay marked as copies
      for var R: TProjectCopyRow in Prev do
        if (not Keep.ContainsKey(LowerCase(R.Path))) and MatchText(R.Path, Result.Evicted) then
        begin
          Rows:= Rows + [R];
          Result.CopyPaths:= Result.CopyPaths + [R.Path];
        end;
    if (Result.Seed.Path <> '') and not Result.Seed.Loaded then
      Result.Seed.Clear:= (Length(Rows) = Length(Sel.Rows)) and ProjectNamesClear(AStore, Libs, Result.CopyPaths);
    Result.SetChanged:= not SamePathSet(Prev, Rows);
    { 2.20: before the new set is stored. Every edge is derived again for it, and a run stopped in between must say so to
      the next one, which finds the set unchanged; a run that ends stamps again. }
    if Result.SetChanged then AStore.SetMetaValue('resolver_fingerprint', '');
    AStore.PutProjectCopies(Rows);
    AStore.SetMetaValue(COND_SELECT_STAMP_KEY, StoredCopyStamp(Sel.Stamp, Length(Rows)));

    if Reason <> '' then
    begin
      Result.Field:= if Mode = ccmOff then 'copies=off' else 'copies=n/a';
      Say(Format('cond-select: %s (%s)', [Result.Field, Reason]));
    end
    else
    begin
      Result.Field:= Format('copies=%d', [Length(Result.CopyPaths)]);
      if Length(Delta) = 0 then
        Say(Format('cond-select: %s (no project define differs from the %s built-ins)', [Result.Field, AInputs.Build.Platform]))
      else if Sel.Reused then
        Say(Format('cond-select: %s (unchanged since the last run; delta %s)', [Result.Field, string.Join(';', Delta)]))
      else
        Say(Format('cond-select: %s (delta %s; %d reachable library unit(s), %d test it, %d differ)',
          [Result.Field, string.Join(';', Delta), Sel.Reachable, Sel.Candidates, Length(Sel.Rows)]));
      for var R: TProjectCopyRow in Rows do
        Say(Format('  copy: %s [%s] from %s', [R.Path, R.Symbols, R.LibraryDb]));
      for var S: string in Skipped do
        Say('NOTE: cond-select: library not compared: ' + S);
      if Length(Sel.Stale) > 0 then
        Say(Format('NOTE: cond-select: %d library unit(s) changed on disk since the library indexed them (library-stale), not compared -- reindex the library: %s',
          [Length(Sel.Stale), JoinSample(Sel.Stale)]));
      if Length(Sel.NoFp) > 0 then
        Say(Format('NOTE: cond-select: %d unit(s) carry no comparable active-code fingerprint (raw-text fallback, or not preprocessed), not copied: %s',
          [Length(Sel.NoFp), JoinSample(Sel.NoFp)]));
      if Length(Rows) > NOTE_COPIES_MIN then
        Say(Format('NOTE: cond-select: %d copies; the defines that copy the most units: %s', [Length(Rows), TopSymbols(Rows)]));
    end;
    if Length(Result.Evicted) > 0 then
      Say(Format('cond-select: %s %d copy(ies) no longer selected: %s',
        [IfThen(AInputs.DryEvict, 'WOULD EVICT (suppressed by --no-prune)', 'evicted'), Length(Result.Evicted), JoinSample(Result.Evicted)]));
  finally
    Keep.Free;
    Libs.Free;
  end;
end;

end.
