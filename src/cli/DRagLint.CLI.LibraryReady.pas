unit DRagLint.CLI.LibraryReady;

/// <summary>Library readiness for library-first resolve (plan 2026-10-28, s.2.1 and s.2.2): can the
/// platform library DB be consulted by a project's call-resolve pass NOW, and which platform's
/// library does a project bind against.</summary>
/// <remarks>Class n: lives in src\cli, not under src\index, so it never moves the extractor hash.
/// Read-only: a probe opens the library with the read-only store and never writes it.
/// A library is never half readable at the SQLite level (WAL snapshots), so readiness is a STAMP
/// question: schema current, not rebuilding, a walk completed, extractor limb equal to this engine.
/// All .pas source: strict 7-bit ASCII, CRLF line endings, no BOM.</remarks>

interface

uses
  DRagLint.Core.Interfaces;

type
  /// <summary>Why a library can (lrReady) or cannot be consulted.</summary>
  /// <remarks>
  /// lrReady = schema current, not rebuilding, completed, extractor limb equal. lrMissing = no file or the other platform's DB. lrRebuilding = rebuild_in_progress=1 (B-23). lrStaleExtractor / lrNewerThanEngine = extractor limb older / newer than this engine. lrNeverCompleted = no completed-walk stamp. lrIncomplete (2.6) = a later index run started and did not finish, and none is writing now (DRagLint.Core.IndexRunState).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.LibraryReady.pas), DRagLint.CLI.IndexRun.PlanLibraryResolve (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.LibraryReady.ClassifyLibraryStamps (DRagLint.CLI.LibraryReady.pas), DRagLint.CLI.LibraryReady.LibraryReadinessToken (DRagLint.CLI.LibraryReady.pas), DRagLint.CLI.LibraryReady.ProbeLibraryReadiness (DRagLint.CLI.LibraryReady.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLibraryReadiness = (
    lrReady,
    lrMissing,
    lrUnreadable,
    lrSchemaOld,
    lrRebuilding,
    lrStaleExtractor,
    lrNewerThanEngine,
    lrNeverCompleted,
    lrIncomplete
  );

  /// <summary>The outcome of evaluating the library an index run would consult (the readiness API
  /// lf-marker, lf-order and the LSP read).</summary>
  /// <remarks>
  /// Active = the run opted in (manifest libraryResolve, or an explicit --library-db) and the
  /// library is not the DB being built. State/Why come from ProbeLibraryReadiness. Refuse = the run
  /// must stop with exit 2 (--require-library and not ready). Explicit = the user named the store
  /// with --library-db: printed, never waited on, never refused.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.CLI.IndexRun.BuildPlanItemInScope (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.DoIndex (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.DoIndexAll (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.EvaluateLibraryGate (DRagLint.CLI.IndexRun.pas), [drag-lint]DRagLint.CLI.IndexRun.ManifestLibraryStores (DRagLint.CLI.IndexRun.pas) ?</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.IndexRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
type
  TLibraryGate = record
    Active        : Boolean;
    Explicit      : Boolean;
    Refuse        : Boolean;
    Platform      : string;
    PlatformSource: string;
    LibDb         : string;
    State         : TLibraryReadiness;
    Why           : string;
    StampFp       : string;
  end;

/// <summary>Short stable token for a state, as printed in notices and stored in the marker.</summary>
/// <param name="AState">The probe result.</param>
/// <returns>'ready', 'missing', 'unreadable', 'schema-old', 'rebuilding', 'stale-extractor',
/// 'newer-than-engine', 'never-completed' or 'incomplete'.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.IndexRun.DoIndexAll (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.EvaluateLibraryGate (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.PlanLibraryResolve (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.OtherVerbs.ComputeInfoIndexVerdict (DRagLint.CLI.OtherVerbs.pas)</para>
/// <para>Returns: 'ready'; 'missing'; 'unreadable'; 'schema-old'; 'rebuilding'; 'stale-extractor'</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LibraryReadinessToken(AState: TLibraryReadiness): string;

/// <summary>Probes whether the library DB at ALibDb may be consulted for APlatform now.</summary>
/// <param name="ALibDb">Library DB path; '' or a missing file reads lrMissing.</param>
/// <param name="APlatform">Platform the project binds against ('Win64'); '' skips the platform check.</param>
/// <param name="AWhy">Human reason, filled for every state including lrReady (the completed-at stamp).</param>
/// <param name="AStampFp">The library's stored indexer_fingerprint ('' when absent).</param>
/// <returns>lrReady only when every stamp says the library finished a walk under this engine's extractor and no later index run
/// (an incremental one keeps the older stamps) was left unfinished; then lrIncomplete, with the reason and the command that finishes it.</returns>
/// <remarks>
/// Read-only (query_only handle, 5 s busy). A stale extractor counts as NOT ready (plan Q1
/// default): binding against an old parse would record a fingerprint the next `info` calls stale.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.IndexRun.EvaluateLibraryGate (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.PlanLibraryResolve (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.OtherVerbs.ComputeInfoIndexVerdict (DRagLint.CLI.OtherVerbs.pas)</para>
/// <para>Calls: DRagLint.CLI.LibraryReady.ClassifyLibraryStamps, DRagLint.Core.IndexRunState.IndexRunIsLive, DRagLint.Core.IndexRunState.IndexRunReason, DRagLint.Core.IndexRunState.ParseIndexRunMarks, DRagLint.Core.Interfaces.ISymbolStore.GetMetaValue, DRagLint.Core.Interfaces.ISymbolStore.IsSchemaCurrent, DRagLint.Storage.Schema.IsSchemaReadable, DRagLint.Storage.SQLite.TSQLiteSymbolStore.Create, System.SysUtils.Format/2</para>
/// <para>Returns: lrMissing; lrSchemaOld; lrIncomplete; lrUnreadable</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Mutates: AStampFp (out), AWhy (out)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.LibraryReady.ClassifyLibraryStamps"/>
/// <seealso cref="DRagLint.Core.IndexRunState.IndexRunIsLive"/>
/// <seealso cref="DRagLint.Core.IndexRunState.IndexRunReason"/>
/// <seealso cref="DRagLint.Core.IndexRunState.ParseIndexRunMarks"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetMetaValue"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ProbeLibraryReadiness(const ALibDb, APlatform: string; out AWhy, AStampFp: string): TLibraryReadiness;

/// <summary>One limb of a stored fingerprint: the text after APrefix up to the next ';'.</summary>
/// <param name="AFingerprint">E.g. 'v=1.26.0-alpha;schema=23;pp=1;plat=win64'.</param>
/// <param name="APrefix">E.g. 'plat=' (matched at a limb start).</param>
/// <returns>The limb value, or '' when absent.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.DocVerbs.KeepStoredBuild (DRagLint.CLI.DocVerbs.pas), DRagLint.CLI.IndexRun.KeepStoredCompiler (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.OneFileRefusal (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.PlanOneFileIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.LibraryReady.ChooseLibraryPlatform (DRagLint.CLI.LibraryReady.pas) (+2 more)</para>
/// <para>Calls: Copy, System.SysUtils.TStringHelper.Split/1, System.SysUtils.TStringHelper.StartsWith/1</para>
/// <para>Returns: ''</para>
/// <seealso cref="System.SysUtils.TStringHelper.Split"/>
/// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FingerprintLimbValue(const AFingerprint, APrefix: string): string;

/// <summary>The platform a project binds its library against, project-authoritative (plan s.2.1).</summary>
/// <param name="APlatformArg">--platform, wins when given.</param>
/// <param name="AProjectFingerprint">The project DB's own indexer_fingerprint ('' when never completed).</param>
/// <param name="ADproj">The project's .dproj (or .dpr); '' skips the dproj step.</param>
/// <param name="ADefaultPlatform">Manifest default platform, the last resort.</param>
/// <param name="ASource">Out: 'arg', 'db-fingerprint', 'dproj' or 'default'.</param>
/// <returns>A platform token such as 'Win64'.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.IndexRun.EvaluateLibraryGate (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.OtherVerbs.ContextDefaultLibraryDb (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.Sbom.DefaultLibraryDb (DRagLint.CLI.Sbom.pas)</para>
/// <para>Calls: DRagLint.CLI.LibraryReady.CanonicalPlatform, DRagLint.CLI.LibraryReady.FingerprintLimbValue, DRagLint.CLI.LibraryReady.PlatformOfDproj</para>
/// <para>Returns: APlatformArg; Stamped; Plat; ADefaultPlatform</para>
/// <para>Mutates: ASource (out)</para>
/// <seealso cref="DRagLint.CLI.LibraryReady.CanonicalPlatform"/>
/// <seealso cref="DRagLint.CLI.LibraryReady.FingerprintLimbValue"/>
/// <seealso cref="DRagLint.CLI.LibraryReady.PlatformOfDproj"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ChooseLibraryPlatform(const APlatformArg, AProjectFingerprint, ADproj, ADefaultPlatform: string;
  out ASource: string): string;

/// <summary>The first recognised platform token of a .dproj's `Platform Condition=` element.</summary>
/// <param name="ADproj">Path of the .dproj (a .dpr is mapped to its sibling .dproj).</param>
/// <returns>The canonical spelling of a KnownPlatforms token (Win32, Win64, Linux64, OSX64, OSXARM64, Android, ...), or '' (no file, no element, unknown token). A non-Windows token is returned as is, so such a project no longer falls to the Win32 manifest default (L-C20).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.ConsumerDbs.PlatformIsDefault (DRagLint.CLI.ConsumerDbs.pas), DRagLint.CLI.CycleFix.CycleFixPlatform (DRagLint.CLI.CycleFix.pas), DRagLint.CLI.LibraryReady.ChooseLibraryPlatform (DRagLint.CLI.LibraryReady.pas), DRagLint.CLI.OtherVerbs.ResolveReadDbsForFileWith (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.Support.EffectiveIndexPlatform (DRagLint.CLI.Support.pas)</para>
/// <para>Calls: Copy, DRagLint.CLI.LibraryReady.CanonicalPlatform, DRagLint.Core.Encoding.TSourceFile.ReadAllText/1, Pos, System.SysUtils.ChangeFileExt, System.SysUtils.ExtractFileExt, System.SysUtils.SameText/2, System.SysUtils.Trim</para>
/// <para>Returns: ''</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.LibraryReady.CanonicalPlatform"/>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllText"/>
/// <seealso cref="System.SysUtils.ChangeFileExt"/>
/// <seealso cref="System.SysUtils.ExtractFileExt"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlatformOfDproj(const ADproj: string): string;

/// <summary>True when the index DB's refs were resolved against a library (its schema_meta external_stores names one).</summary>
/// <param name="pDb">Path of the index DB (or a scratch copy); opened read-only and released before return.</param>
/// <returns>True when external_stores starts a JSON store list; False for a DB indexed without a library.</returns>
/// <remarks>2.4 UNWITHREBIND24 / 2.5 CYCLEFIXREINDEX25: a child re-index must bind with the SAME lookup the DB was built with, so callers pass --library-db only when this is True.</remarks>
function DbBoundWithLibrary(const pDb: string): Boolean;

/// <summary>The same question for an open store.</summary>
/// <param name="pStore">The project index; not owned.</param>
/// <returns>True when schema_meta external_stores starts a JSON store list; False for an index built without a library.</returns>
/// <remarks>The one reader of that row (INT25): DbBoundWithLibrary and the refactor hint (CLI.AmbigHint) both use it. pStore must be a
/// TSQLiteSymbolStore: the checked cast raises EInvalidCast on any other store.</remarks>
function StoreBoundWithLibrary(const pStore: ISymbolStore): Boolean;

implementation

uses
  DRagLint.Core.Encoding,
    System.SysUtils
  , System.DateUtils
  , System.IOUtils
  , DRagLint.Core.IndexRunState  // dl:unit DRagLint.Core.IndexRunState accepted -- the schema_meta key travels with the parser of its value
  , DRagLint.Core.Model
  , DRagLint.Core.Versions
  , DRagLint.Index.Freshness
  , DRagLint.Storage.SQLite
  , DRagLint.Storage.Schema { 150 SC: IsSchemaReadable -- a readable library is ready to read }  // dl:unit DRagLint.Storage.Schema accepted -- 150 SC: SCHEMA_READ_MIN (and SCHEMA_VERSION) are the read-compat bounds every read gate compares; they travel with the schema
  , DRagLint.Preprocess.Profile
  ;

function StoreBoundWithLibrary(const pStore: ISymbolStore): Boolean;
begin
  Result:= (pStore as TSQLiteSymbolStore).GetMetaValue('external_stores').StartsWith('[{');
end;

function DbBoundWithLibrary(const pDb: string): Boolean;
begin
  var Store: ISymbolStore:= TSQLiteSymbolStore.CreateReadable(pDb);
  Result:= StoreBoundWithLibrary(Store);
end;

function LibraryReadinessToken(AState: TLibraryReadiness): string;
begin
  case AState of
    lrReady          : Result:= 'ready';
    lrMissing        : Result:= 'missing';
    lrUnreadable     : Result:= 'unreadable';
    lrSchemaOld      : Result:= 'schema-old';
    lrRebuilding     : Result:= 'rebuilding';
    lrStaleExtractor : Result:= 'stale-extractor';
    lrNewerThanEngine: Result:= 'newer-than-engine';
    lrIncomplete     : Result:= 'incomplete';
  else                 Result:= 'never-completed';
  end;
end;

function FingerprintLimbValue(const AFingerprint, APrefix: string): string;
begin
  Result:= '';
  var Limbs: TArray<string>:= AFingerprint.Split([';']);
  for var L: string in Limbs do
    if L.StartsWith(APrefix) then Exit(Copy(L, Length(APrefix) + 1, MaxInt));
end;

/// <summary>The same decision as ProbeLibraryReadiness over already-read stamps; pure, for tests and `info`.</summary>
/// <param name="AFingerprint">indexer_fingerprint value ('' = absent).</param>
/// <param name="AIndexedAt">indexed_at_unix value ('' = absent).</param>
/// <param name="ARebuilding">rebuild_in_progress = '1'.</param>
/// <param name="APlatform">Expected platform ('' = skip).</param>
/// <param name="AEngineExtractor">The engine's extractor version.</param>
/// <param name="AWhy">Human reason.</param>
/// <returns>The readiness; schema currency is the caller's check.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LibraryReady.ProbeLibraryReadiness (DRagLint.CLI.LibraryReady.pas)</para>
/// <para>Calls: DRagLint.CLI.LibraryReady.FingerprintLimbValue, DRagLint.Core.Versions.CompareDottedVersions, Format, FormatDateTime, SameText, StrToInt64Def, UnixToDateTime</para>
/// <para>Returns: lrRebuilding; lrNeverCompleted; lrMissing; lrStaleExtractor; lrNewerThanEngine; lrReady</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 36 lines (full implementation)</para>
/// <para>Mutates: AWhy (out)</para>
/// <seealso cref="DRagLint.CLI.LibraryReady.FingerprintLimbValue"/>
/// <seealso cref="DRagLint.Core.Versions.CompareDottedVersions"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ClassifyLibraryStamps(const AFingerprint, AIndexedAt: string; ARebuilding: Boolean;
  const APlatform, AEngineExtractor: string; out AWhy: string): TLibraryReadiness;
begin
  AWhy:= '';
  if ARebuilding then
  begin
    AWhy:= 'rebuild in progress (rebuild_in_progress=1)';
    Exit(lrRebuilding);
  end;
  if (AFingerprint = '') or (AIndexedAt = '') then
  begin
    AWhy:= 'no completed walk stamped (killed first index run?)';
    Exit(lrNeverCompleted);
  end;
  var Plat: string:= FingerprintLimbValue(AFingerprint, 'plat=');
  if (APlatform <> '') and (Plat <> '') and not SameText(Plat, APlatform) then
  begin
    AWhy:= 'this is the ' + Plat + ' library, not ' + APlatform;
    Exit(lrMissing);
  end;
  var Ver: string:= FingerprintLimbValue(AFingerprint, 'v=');
  var Cmp: Integer:= CompareDottedVersions(Ver, AEngineExtractor);
  if Cmp < 0 then
  begin
    AWhy:= Format('stale-extractor (v=%s, engine %s)', [Ver, AEngineExtractor]);
    Exit(lrStaleExtractor);
  end;
  if Cmp > 0 then
  begin
    AWhy:= Format('built by a newer extractor (v=%s, engine %s)', [Ver, AEngineExtractor]);
    Exit(lrNewerThanEngine);
  end;
  var Unix: Int64:= StrToInt64Def(AIndexedAt, 0);
  AWhy:= 'v=' + Ver;
  if Unix > 0 then AWhy:= AWhy + ', completed ' + FormatDateTime('yyyy-mm-dd hh:nn', UnixToDateTime(Unix, False));
  Result:= lrReady;
end;

function ProbeLibraryReadiness(const ALibDb, APlatform: string; out AWhy, AStampFp: string): TLibraryReadiness;
var
  Store: ISymbolStore;
  Found: Integer;
  Need : Integer;
begin
  AStampFp:= '';
  AWhy    := '';
  if (ALibDb = '') or not TFile.Exists(ALibDb) then
  begin
    AWhy:= 'no library index file';
    Exit(lrMissing);
  end;
  try
    Store:= TSQLiteSymbolStore.Create(ALibDb, {AReadOnly=}True);
    Store.IsSchemaCurrent(Found, Need);
    if not IsSchemaReadable(Found) then // 150 SC: readable (>= SCHEMA_READ_MIN) is ready to READ
    begin
      AWhy:= Format('schema v%d, this engine needs v%d', [Found, SCHEMA_READ_MIN]);
      Exit(lrSchemaOld);
    end;
    AStampFp:= Store.GetMetaValue(INDEXER_FINGERPRINT_META_KEY);
    Result  := ClassifyLibraryStamps(AStampFp, Store.GetMetaValue(INDEXED_AT_KEY),
      Store.GetMetaValue(REBUILD_IN_PROGRESS_META_KEY) = '1', APlatform, DRAGLINT_EXTRACTOR_VERSION, AWhy);
    { 2.6: an incremental run keeps the last completed run's stamps, so only its mark says the library is partial.
      While a run is writing, the mark is the running one's and says nothing yet. }
    if (Result = lrReady) and not IndexRunIsLive(ALibDb) then
    begin
      var Marks: TArray<TIndexRunMark>:= ParseIndexRunMarks(Store.GetMetaValue(INDEX_RUN_STATE_META_KEY));
      if Length(Marks) > 0 then
      begin
        AWhy  := IndexRunReason(Marks) + '; finish it with: ' + Marks[0].Command;
        Result:= lrIncomplete;
      end;
    end;
  except
    on E: Exception do
    begin
      AWhy  := E.ClassName + ': ' + E.Message;
      Result:= lrUnreadable;
    end;
  end;
end;

{ The KnownPlatforms spelling of AToken (case-insensitive), or '' when it is not one. }
function CanonicalPlatform(const AToken: string): string;
begin
  Result:= '';
  for var Known: string in KnownPlatforms do
    if SameText(Known, AToken) then Exit(Known);
end;

function PlatformOfDproj(const ADproj: string): string;
begin
  Result:= '';
  var Path: string:= ADproj;
  if SameText(ExtractFileExt(Path), '.dpr') then Path:= ChangeFileExt(Path, '.dproj');
  if (Path = '') or not TFile.Exists(Path) then Exit;
  var Xml: string:= '';
  try
    Xml:= TSourceFile.ReadAllText(Path);
  except
    on E: Exception do Xml:= '';
  end;
  var P1: Integer:= Pos('<Platform Condition=', Xml);
  while P1 > 0 do
  begin
    P1:= Pos('>', Xml, P1);
    if P1 = 0 then Break;
    var P2: Integer:= Pos('<', Xml, P1 + 1);
    if P2 = 0 then Break;
    var Tok: string:= Trim(Copy(Xml, P1 + 1, P2 - P1 - 1));
    var Canon: string:= CanonicalPlatform(Tok);
    if Canon <> '' then Exit(Canon);
    P1:= Pos('<Platform Condition=', Xml, P2);
  end;
end;

function ChooseLibraryPlatform(const APlatformArg, AProjectFingerprint, ADproj, ADefaultPlatform: string;
  out ASource: string): string;
begin
  if APlatformArg <> '' then
  begin
    ASource:= 'arg';
    Exit(APlatformArg);
  end;
  var Plat: string:= FingerprintLimbValue(AProjectFingerprint, 'plat=');
  var Stamped: string:= CanonicalPlatform(Plat);
  if Stamped <> '' then
  begin
    ASource:= 'db-fingerprint';
    Exit(Stamped);
  end;
  Plat:= PlatformOfDproj(ADproj);
  if Plat <> '' then
  begin
    ASource:= 'dproj';
    Exit(Plat);
  end;
  ASource:= 'default';
  Result := ADefaultPlatform;
end;

end.
