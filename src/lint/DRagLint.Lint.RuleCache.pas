unit DRagLint.Lint.RuleCache;

{ The on-disk cache of the whole-graph project rules that read ONLY the indexes
  (spec docs\superpowers\specs\2026-10-14-whole-graph-rule-cache.md).

  `lint <file> --db` is spawned by the IDE on every tab switch, edit and save,
  and three of its project rules -- circular-uses, enum-helper-separate-units,
  duplicate-global-decl -- answer the same thing for every file until an index
  changes. Each lint is a fresh process, so the reuse has to be on disk.

  THE KEY IS THE INDEX FILES' STATS, not the index's own stamps: every SQLite
  writer changes the size or last-write time of the .sqlite or its -wal, so an
  older engine, another team's pinned engine, a one-file reindex or a resolver
  pass all invalidate an entry -- while `indexed_at_unix` is not written by
  every path. The price is an occasional false invalidation (a checkpoint that
  changed nothing), i.e. one slow lint.

  repeated-type-switch is deliberately NOT cacheable: it parses the SOURCE
  files (TAstParseCache), so its answer moves with edits no index stat sees. }

interface

uses
  DRagLint.Core.Model
  ;

const
  /// <summary>The rules whose answer depends only on the project and library
  /// indexes, and so may be served from this cache.</summary>
  /// <remarks>enum-ordinal-persisted and dfm-event-handler-missing joined on 2026-11-01:
  /// both scan every file of the index (4.9 s + 2.6 s on ORM3 Micronite2027), and recomputing
  /// them on every IDE lint pushed COMMON\BASICS.PAS past the live runner's 8 s budget.
  /// enum-ordinal-persisted also reads the enum's DECLARATION text from disk; a disk edit
  /// with no reindex is the one case its cached answer can trail (its line numbers come from
  /// the index either way). duplicate-global-decl reads the text of duplicated records / classes / enums the
  /// same way since 1.69 (EXT-FP), and of duplicated routines (LINT-FP2).</remarks>
  CACHED_RULES: array[0..4] of string = ('circular-uses', 'enum-helper-separate-units', 'duplicate-global-decl',
    'enum-ordinal-persisted', 'dfm-event-handler-missing');

type
  /// <summary>What an entry is valid for: the engine build, the project index and
  /// the library index (or none), each as a path plus file-stat signature.</summary>
  /// <remarks>
  /// Two keys are the same only when all three parts are identical.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.RuleCache.pas) ?, DRagLint.CLI.IndexRun.WarmRuleCache (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.LintRun.ResolveRuleCacheEntry (DRagLint.CLI.LintRun.pas)</para>
  /// <para>Used in units: DRagLint.CLI.IndexRun, DRagLint.CLI.LintRun, DRagLint.Lint.RuleCache</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRuleCacheKey = record
    /// <summary>DRAGLINT_VERSION plus the running exe's size and last-write time,
    /// so a rebuilt engine with changed rule code never reads an old entry.</summary>
    Engine : string;
    /// <summary>Normalised project-index path plus the .sqlite and -wal signatures.</summary>
    Project: string;
    /// <summary>'' when no library index was used; otherwise its path plus signatures.</summary>
    LibraryDb: string;
    /// <summary>Reads the key for the indexes as they are on disk now.</summary>
    /// <param name="AProjectDb">The project index the run reads.</param>
    /// <param name="ALibraryDbUsed">The library index actually OPENED for the run, or ''
    /// when none was (missing, stale or not wanted) -- the answer differs, so the key must.</param>
    /// <returns>The key. Never raises; an unreadable file contributes '-'.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.WarmRuleCache (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.LintRun.ResolveRuleCacheEntry (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: DRagLint.Lint.RuleCache.IndexSig, DRagLint.Lint.RuleCache.StatSig, ParamStr</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.RuleCache.IndexSig"/>
    /// <seealso cref="DRagLint.Lint.RuleCache.StatSig"/>
    /// <seealso cref="DRagLint.Lint.RuleCache.TRuleCacheKey.SameAs"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Take(const AProjectDb, ALibraryDbUsed: string): TRuleCacheKey; static;
    /// <summary>True when every part of the two keys is identical.</summary>
    /// <param name="AOther">The key to compare with.</param>
    /// <returns>True on an exact match.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.WarmRuleCache (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.LintRun.ResolveRuleCacheEntry (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Returns: (Engine = AOther.Engine) and (Project = AOther.Project) and (LibraryDb = AOther.LibraryDb)</para>
    /// <para>Reads: Engine, Project, LibraryDb</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Lint.RuleCache.TRuleCacheKey.Take"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SameAs(const AOther: TRuleCacheKey): Boolean;
  end;

  /// <summary>One cached answer: its key, the rule ids it holds, and their findings
  /// over the WHOLE project index.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.Support.pas) ?, [drag-lint]declaration (DRagLint.Lint.RuleCache.pas) ?, [drag-lint]DRagLint.CLI.IndexRun.WarmRuleCache (DRagLint.CLI.IndexRun.pas) ?, [drag-lint]DRagLint.CLI.LintRun.ResolveRuleCacheEntry (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.LintRun.WholeGraphProvider (DRagLint.CLI.LintRun.pas), [drag-lint]DRagLint.CLI.Support.ComputeRuleCacheEntry (DRagLint.CLI.Support.pas), [drag-lint]DRagLint.Lint.RuleCache.TRuleCache.Save (DRagLint.Lint.RuleCache.pas) ?, [drag-lint]DRagLint.Lint.RuleCache.TRuleCache.TryLoad (DRagLint.Lint.RuleCache.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.IndexRun, [drag-lint]DRagLint.CLI.LintRun, [drag-lint]DRagLint.CLI.Support, [drag-lint]DRagLint.Lint.RuleCache</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRuleCacheEntry = record
    /// <summary>What the entry is valid for.</summary>
    Key     : TRuleCacheKey;
    /// <summary>The rules computed into this entry (a subset of CACHED_RULES).</summary>
    RuleIds : TArray<string>;
    /// <summary>Every finding of those rules, every field preserved.</summary>
    Findings: TArray<TLintFinding>;
    /// <summary>True when the entry was computed with ARuleId (case-insensitive).</summary>
    /// <param name="ARuleId">A rule id.</param>
    /// <returns>True when held.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.ResolveRuleCacheEntry (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: System.StrUtils.MatchText</para>
    /// <para>Returns: MatchText(ARuleId, RuleIds)</para>
    /// <para>Reads: RuleIds</para>
    /// <seealso cref="System.StrUtils.MatchText"/>
    /// <seealso cref="DRagLint.Lint.RuleCache.TRuleCacheEntry.FindingsFor"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Holds(const ARuleId: string): Boolean;
    /// <summary>The entry's findings of one rule, in their stored order.</summary>
    /// <param name="ARuleId">A rule id.</param>
    /// <returns>The findings; empty when none or not held.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.ResolveRuleCacheEntry (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.WholeGraphProvider (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: System.SysUtils.SameText/2</para>
    /// <para>Reads: Findings</para>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.Lint.RuleCache.TRuleCacheEntry.Holds"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindingsFor(const ARuleId: string): TArray<TLintFinding>;
  end;

  /// <summary>Location, load and atomic save of rule-cache entries.</summary>
  /// <remarks>
  /// Stateless. The directory is DRAGLINT_RULE_CACHE_DIR when set, else
  /// %LOCALAPPDATA%\drag-lint\cache. DRAGLINT_RULE_CACHE=0 turns the cache off for
  /// readers and writers alike.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.Common.AcquireIndexLock (DRagLint.CLI.Common.pas), DRagLint.CLI.IndexRun.WarmRuleCache (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.WarmRuleCacheAfterIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.LintRun.ResolveRuleCacheEntry (DRagLint.CLI.LintRun.pas), DRagLint.CLI.OtherVerbs.DoWarmRuleCache (DRagLint.CLI.OtherVerbs.pas)</para>
  /// <para>Used in units: DRagLint.CLI.Common, DRagLint.CLI.IndexRun, DRagLint.CLI.LintRun, DRagLint.CLI.OtherVerbs</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRuleCache = class
  public
    /// <summary>False when DRAGLINT_RULE_CACHE is '0'.</summary>
    /// <returns>Whether the cache may be read or written.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.WarmRuleCache (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.IndexRun.WarmRuleCacheAfterIndex (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.LintRun.ResolveRuleCacheEntry (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: System.SysUtils.GetEnvironmentVariable</para>
    /// <para>Returns: GetEnvironmentVariable('DRAGLINT_RULE_CACHE') &lt;&gt; '0'</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
    /// <seealso cref="DRagLint.Lint.RuleCache.TRuleCache.PathFor"/>
    /// <seealso cref="DRagLint.Lint.RuleCache.TRuleCache.Save"/>
    /// <seealso cref="DRagLint.Lint.RuleCache.TRuleCache.SweepStaleTmp"/>
    /// <seealso cref="DRagLint.Lint.RuleCache.TRuleCache.TryLoad"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Enabled: Boolean; static;
    /// <summary>The entry file for a project index (one entry per index path).</summary>
    /// <param name="AProjectDb">The project index path.</param>
    /// <returns>The full path of its cache file; '' when no directory can be determined.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.RuleCache.TRuleCache.Save (DRagLint.Lint.RuleCache.pas), DRagLint.Lint.RuleCache.TRuleCache.SweepStaleTmp (DRagLint.Lint.RuleCache.pas), DRagLint.Lint.RuleCache.TRuleCache.TryLoad (DRagLint.Lint.RuleCache.pas)</para>
    /// <para>Calls: Copy, System.SysUtils.ExpandFileName, System.SysUtils.GetEnvironmentVariable, System.SysUtils.LowerCase/1</para>
    /// <para>Returns: TPath.Combine(Dir, ENTRY_PREFIX + Copy(H, 1, HASH_HEX_CHARS) + ENTRY_EXT)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.ExpandFileName"/>
    /// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="DRagLint.Lint.RuleCache.TRuleCache.Enabled"/>
    /// <seealso cref="DRagLint.Lint.RuleCache.TRuleCache.Save"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function PathFor(const AProjectDb: string): string; static;
    /// <summary>Loads the entry for AProjectDb.</summary>
    /// <param name="AProjectDb">The project index path.</param>
    /// <param name="AEntry">The entry, when the result is True.</param>
    /// <param name="AWhy">Why there is no entry, when the result is False.</param>
    /// <returns>True when a well-formed entry was read. The caller still compares keys.</returns>
    /// <remarks>
    /// Never raises: a missing, truncated or malformed file is a miss. An entry read counts as new again (2.8): its
    /// last-write time is moved to now when it is more than a day old.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.ResolveRuleCacheEntry (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: Default, DRagLint.Lint.RuleCache.FindingFromJson, DRagLint.Lint.RuleCache.MarkUsed, DRagLint.Lint.RuleCache.TRuleCache.PathFor, System.JSON.TJSONAncestor.Value, System.JSON.TJSONValue.GetValue/1, System.JSON.TJSONValue.ParseJSONValue/3, System.SysUtils.TEncoding.GetUTF8</para>
    /// <para>Returns: False; True</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Mutates: AEntry (out), AWhy (out)</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.RuleCache.FindingFromJson"/>
    /// <seealso cref="DRagLint.Lint.RuleCache.MarkUsed"/>
    /// <seealso cref="DRagLint.Lint.RuleCache.TRuleCache.PathFor"/>
    /// <seealso cref="System.JSON.TJSONAncestor.Value"/>
    /// <seealso cref="System.JSON.TJSONValue.GetValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function TryLoad(const AProjectDb: string; out AEntry: TRuleCacheEntry; out AWhy: string): Boolean; static;
    /// <summary>Writes AEntry for AProjectDb atomically (temp file, then rename over). A new entry also keeps the folder
    /// within its limits: the 500 newest entries, none older than 30 days (2.8).</summary>
    /// <param name="AProjectDb">The project index path.</param>
    /// <param name="AEntry">The entry to store.</param>
    /// <param name="AWhy">Why nothing was written, when the result is False.</param>
    /// <returns>True when the entry is on disk. Never raises.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.IndexRun.WarmRuleCache (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.LintRun.ResolveRuleCacheEntry (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: DeleteFile, DRagLint.Core.DirWalk.CreateFolderIfMissing, DRagLint.Lint.RuleCache.FindingToJson, DRagLint.Lint.RuleCache.SweepOldEntries, DRagLint.Lint.RuleCache.TRuleCache.PathFor, GetCurrentProcessId, GetLastError, MoveFileEx, PChar, System.JSON.TJSONAncestor.ToJSON/0 (+10 more)</para>
    /// <para>Returns: False; True</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Mutates: AWhy (out)</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.DirWalk.CreateFolderIfMissing"/>
    /// <seealso cref="DRagLint.Lint.RuleCache.FindingToJson"/>
    /// <seealso cref="DRagLint.Lint.RuleCache.SweepOldEntries"/>
    /// <seealso cref="DRagLint.Lint.RuleCache.TRuleCache.PathFor"/>
    /// <seealso cref="System.JSON.TJSONAncestor.ToJSON"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Save(const AProjectDb: string; const AEntry: TRuleCacheEntry; out AWhy: string): Boolean; static;
    /// <summary>Deletes the .tmp-&lt;pid&gt; files Save left for AProjectDb when its writer was stopped mid-write.</summary>
    /// <param name="AProjectDb">The project index path.</param>
    /// <returns>How many leftover files were deleted.</returns>
    /// <remarks>
    /// A background warm that is stopped (shutdown, a newer index, TerminateProcess) can die between
    /// WriteAllText and the rename, leaving rules-&lt;hash&gt;.json.tmp-&lt;pid&gt;. A file whose pid is still a live process
    /// is left alone (a running writer owns it); so is this process's own. Never raises.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Common.AcquireIndexLock (DRagLint.CLI.Common.pas), DRagLint.CLI.OtherVerbs.DoWarmRuleCache (DRagLint.CLI.OtherVerbs.pas)</para>
    /// <para>Calls: Cardinal, CloseHandle, Copy, DeleteFile, DRagLint.Lint.RuleCache.TRuleCache.PathFor, GetCurrentProcessId, GetLastError, OpenProcess, PChar, System.SysUtils.ExtractFileDir, System.SysUtils.ExtractFileName, System.SysUtils.StrToIntDef, WaitForSingleObject</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.RuleCache.TRuleCache.PathFor"/>
    /// <seealso cref="System.SysUtils.ExtractFileDir"/>
    /// <seealso cref="System.SysUtils.ExtractFileName"/>
    /// <seealso cref="System.SysUtils.StrToIntDef"/>
    /// <seealso cref="DRagLint.Lint.RuleCache.TRuleCache.Enabled"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function SweepStaleTmp(const AProjectDb: string): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.Core.DirWalk,
  Winapi.Windows
  , System.IOUtils
  , System.JSON
  , System.Hash
  , System.StrUtils
  , System.DateUtils
  , System.Math
  , System.Diagnostics
  , System.Generics.Collections
  , System.Generics.Defaults
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  ;

const
  CACHE_FORMAT = 1;
  DWORD_BITS   = 32; { a FILETIME / file size arrives as two DWORD halves }
  HASH_HEX_CHARS = 16; { enough to keep index paths apart; the key still names the full path }
  ENTRY_PREFIX = 'rules-';
  ENTRY_EXT    = '.json';
  { 2.8 SIBLING28: the limits of the folder. One entry per index PATH was kept for ever, so every index built at a temporary
    path left one: 345,706 files, 592 MB on a machine that builds test indexes all day. }
  ENTRY_FILE_RX = '^rules-[0-9a-f]{16}\.json(\.tmp-[0-9]+)?$'; { what Save writes, and nothing else }
  KEEP_ENTRIES  = 500;
  KEEP_DAYS     = 30;
  TMP_KEEP_DAYS = 1;           { a writer that was stopped }
  TICKS_PER_DAY: Int64 = Int64(24) * 60 * 60 * 10 * 1000 * 1000; { a FILETIME counts 100 ns }
  LOCK_FILE     = 'rules-sweep.lock';
  SWEEP_EVERY_MINUTES = 10;
  SWEEP_BUDGET_MS     = 2000;  { a large backlog goes in several sweeps }
{ size:lastwrite-FILETIME of one file, or '-' when it does not exist or cannot be read.

  READ THROUGH A HANDLE, not GetFileAttributesEx: for a file another process holds
  open and is writing -- exactly an index mid-reindex -- the attribute query can
  report a lagging size / last-write time, and a key that does not move is a
  cache that serves an old answer (whole-branch review). A handle opened for
  attributes only, sharing everything, reads the live values and blocks no one. }
function StatSig(const APath: string): string;
var
  H   : THandle;
  Info: TByHandleFileInformation;
begin
  Result:= '-';
  if APath = '' then Exit;
  H:= CreateFile(PChar(APath), FILE_READ_ATTRIBUTES,
                 FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,
                 nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  if H = INVALID_HANDLE_VALUE then Exit;
  try
    if not GetFileInformationByHandle(H, Info) then Exit;
    Result:= Format('%d:%d', [(Int64(Info.nFileSizeHigh) shl DWORD_BITS) or Info.nFileSizeLow,
                              (Int64(Info.ftLastWriteTime.dwHighDateTime) shl DWORD_BITS) or Info.ftLastWriteTime.dwLowDateTime]);
  finally
    CloseHandle(H);
  end;
end;

{ The -wal as part of the key -- but only when it HOLDS something. SQLite creates
  an empty -wal for every connection, readers included, and deletes it again on
  close, so its last-write time is a per-run timestamp: keyed raw, no two runs
  ever matched (measured: run 2 always `miss (key)`). An empty -wal carries no
  data; a non-empty one holds real uncheckpointed writes and stays in the key. }
function WalSig(const ADb: string): string;
begin
  Result:= StatSig(ADb + '-wal');
  if StartsStr('0:', Result) then Result:= '-';
end;

function IndexSig(const ADb: string): string;
begin
  Result:= LowerCase(ExpandFileName(ADb)) + '|' + StatSig(ADb) + '|' + WalSig(ADb);
end;

class function TRuleCacheKey.Take(const AProjectDb, ALibraryDbUsed: string): TRuleCacheKey;
begin
  Result.Engine := DRAGLINT_VERSION + '|' + StatSig(ParamStr(0));
  Result.Project:= IndexSig(AProjectDb);
  Result.LibraryDb:= if ALibraryDbUsed = '' then '' else IndexSig(ALibraryDbUsed);
end;

function TRuleCacheKey.SameAs(const AOther: TRuleCacheKey): Boolean;
begin
  Result:= (Engine = AOther.Engine) and (Project = AOther.Project) and (LibraryDb = AOther.LibraryDb);
end;

function TRuleCacheEntry.Holds(const ARuleId: string): Boolean;
begin
  Result:= MatchText(ARuleId, RuleIds);
end;

function TRuleCacheEntry.FindingsFor(const ARuleId: string): TArray<TLintFinding>;
begin
  Result:= nil;
  for var F: TLintFinding in Findings do
    if SameText(F.RuleId, ARuleId) then Result:= Result + [F];
end;

class function TRuleCache.Enabled: Boolean;
begin
  Result:= GetEnvironmentVariable('DRAGLINT_RULE_CACHE') <> '0';
end;

class function TRuleCache.PathFor(const AProjectDb: string): string;
begin
  var Dir: string:= GetEnvironmentVariable('DRAGLINT_RULE_CACHE_DIR');
  if Dir = '' then
  begin
    var Local: string:= GetEnvironmentVariable('LOCALAPPDATA');
    if Local = '' then Exit('');
    Dir:= TPath.Combine(Local, 'drag-lint\cache');
  end;
  var H: string:= THashSHA2.GetHashString(LowerCase(ExpandFileName(AProjectDb)));
  Result:= TPath.Combine(Dir, ENTRY_PREFIX + Copy(H, 1, HASH_HEX_CHARS) + ENTRY_EXT);
end;

function FindingToJson(const F: TLintFinding): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('id'          , TJSONNumber.Create(F.Id));
  Result.AddPair('rule'        , F.RuleId);
  Result.AddPair('file_id'     , TJSONNumber.Create(F.FileId));
  Result.AddPair('file_path'   , F.FilePath);
  Result.AddPair('start_line'  , TJSONNumber.Create(F.StartLine));
  Result.AddPair('start_col'   , TJSONNumber.Create(F.StartCol));
  Result.AddPair('end_line'    , TJSONNumber.Create(F.EndLine));
  Result.AddPair('end_col'     , TJSONNumber.Create(F.EndCol));
  Result.AddPair('severity'    , F.Severity);
  Result.AddPair('message'     , F.Message);
  Result.AddPair('symbol_name' , F.SymbolName);
  Result.AddPair('metric'      , TJSONNumber.Create(F.Metric));
  Result.AddPair('related_file', F.RelatedFile);
  Result.AddPair('related_line', TJSONNumber.Create(F.RelatedLine));
  Result.AddPair('scope_file'  , F.ScopeFile);
  Result.AddPair('scope_line'  , TJSONNumber.Create(F.ScopeLine));
end;

{ Every field is REQUIRED: GetValue<T> raises on a missing one, and TryLoad turns
  that into a miss rather than serving a finding with a silently zeroed field. }
function FindingFromJson(const O: TJSONObject): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.Id         := O.GetValue<Int64  >('id'          );
  Result.RuleId     := O.GetValue<string >('rule'        );
  Result.FileId     := O.GetValue<Int64  >('file_id'     );
  Result.FilePath   := O.GetValue<string >('file_path'   );
  Result.StartLine  := O.GetValue<Integer>('start_line'  );
  Result.StartCol   := O.GetValue<Integer>('start_col'   );
  Result.EndLine    := O.GetValue<Integer>('end_line'    );
  Result.EndCol     := O.GetValue<Integer>('end_col'     );
  Result.Severity   := O.GetValue<string >('severity'    );
  Result.Message    := O.GetValue<string >('message'     );
  Result.SymbolName := O.GetValue<string >('symbol_name' );
  Result.Metric     := O.GetValue<Integer>('metric'      );
  Result.RelatedFile:= O.GetValue<string >('related_file');
  Result.RelatedLine:= O.GetValue<Integer>('related_line');
  Result.ScopeFile  := O.GetValue<string >('scope_file'  );
  Result.ScopeLine  := O.GetValue<Integer>('scope_line'  );
end;

{ An entry that serves a hit counts as new again, so the sweep drops what nobody reads. Once a day is enough. }
procedure MarkUsed(const APath: string);
begin
  try
    var NowUtc: TDateTime:= TTimeZone.Local.ToUniversalTime(Now);
    if TFile.GetLastWriteTimeUtc(APath) < IncDay(NowUtc, -1) then TFile.SetLastWriteTimeUtc(APath, NowUtc);
  except  // dl:ok try-except-swallowed@2bb3 -- REVIEWED 2026-12-25 (SIBLING28): the entry was read; only its age stays
    on E: Exception do Exit; { read-only or just replaced: the entry was read, nothing else matters }
  end;
end;

class function TRuleCache.TryLoad(const AProjectDb: string; out AEntry: TRuleCacheEntry; out AWhy: string): Boolean;
begin
  Result:= False;
  AEntry:= Default(TRuleCacheEntry);
  AWhy  := '';
  var Path: string:= PathFor(AProjectDb);
  if (Path = '') or not TFile.Exists(Path) then
  begin
    AWhy:= 'none';
    Exit;
  end;
  var Root: TJSONValue:= nil;
  try
    try
      Root:= TJSONObject.ParseJSONValue(TFile.ReadAllText(Path, TEncoding.UTF8), False, True);
      var O: TJSONObject:= Root as TJSONObject;
      if O.GetValue<Integer>('format') <> CACHE_FORMAT then
      begin
        AWhy:= 'format';
        Exit;
      end;
      var K: TJSONObject:= O.GetValue<TJSONObject>('key');
      AEntry.Key.Engine := K.GetValue<string>('engine');
      AEntry.Key.Project:= K.GetValue<string>('project');
      AEntry.Key.LibraryDb:= K.GetValue<string>('library');
      for var R: TJSONValue in O.GetValue<TJSONArray>('rules') do
        AEntry.RuleIds:= AEntry.RuleIds + [R.Value];
      for var V: TJSONValue in O.GetValue<TJSONArray>('findings') do
        AEntry.Findings:= AEntry.Findings + [FindingFromJson(V as TJSONObject)];
      Result:= True;
      MarkUsed(Path);
    except
      { A cache that cannot be read is a MISS by contract (AC8), never an error:
        the run computes live and the next write replaces the file. The reason
        reaches the user through the caller's `rule-cache: miss (<why>)` line. }
      on E: Exception do
      begin
        AEntry:= Default(TRuleCacheEntry);
        AWhy  := 'unreadable: ' + E.ClassName;
        Result:= False;
      end;
    end;
  finally
    Root.Free;
  end;
end;

class function TRuleCache.SweepStaleTmp(const AProjectDb: string): Integer;
begin
  Result:= 0;
  var Path: string:= PathFor(AProjectDb);
  if Path = '' then Exit;
  try
    var Prefix: string:= ExtractFileName(Path) + '.tmp-';
    for var Leftover: string in TDirectory.GetFiles(ExtractFileDir(Path), Prefix + '*') do
    begin
      var Pid: Integer:= StrToIntDef(Copy(ExtractFileName(Leftover), Length(Prefix) + 1, MaxInt), 0);
      if (Pid <= 0) or (Cardinal(Pid) = GetCurrentProcessId) then Continue;
      var H: THandle:= OpenProcess(SYNCHRONIZE, False, Pid);
      if H <> 0 then
      begin
        { 1.66 INPROC: an EXITED process stays openable while anyone still holds a handle to it
          (its parent, a console host); only a signalled-or-not wait tells it from a live writer. }
        var Exited: Boolean:= WaitForSingleObject(H, 0) = WAIT_OBJECT_0;
        CloseHandle(H);
        if not Exited then Continue; { a live process: its writer may still be mid-write }
      end
      else if GetLastError <> ERROR_INVALID_PARAMETER then Continue; { access denied etc: it exists }
      if DeleteFile(PChar(Leftover)) then Inc(Result);
    end;
  except
    on E: Exception do Result:= 0; { a sweep is housekeeping: a missing folder or a locked file costs nothing }
  end;
end;

type
  TCacheFile = record
    Path   : string;
    Written: Int64; { last write, as a FILETIME (UTC) }
  end;

function TicksOf(const ATime: TFileTime): Int64;
begin
  Result:= (Int64(ATime.dwHighDateTime) shl DWORD_BITS) or ATime.dwLowDateTime;
end;

{ The entries that go: a temp file older than TMP_KEEP_DAYS, an entry older than KEEP_DAYS, and all but the KEEP_ENTRIES
  newest; oldest first. Files with any other name are never listed. }
function EntriesToDrop(const ADir: string; ANow: Int64): TArray<TCacheFile>;
var
  Found: TSearchRec;
begin
  Result:= nil;
  var Drop: TList<TCacheFile>:= TList<TCacheFile>.Create;
  var Kept: TList<TCacheFile>:= TList<TCacheFile>.Create;
  try
    var Name: TRegEx:= TRegEx.Create(ENTRY_FILE_RX);
    if System.SysUtils.FindFirst(TPath.Combine(ADir, ENTRY_PREFIX + '*'), faNormal, Found) = 0 then
    try
      repeat
        if not Name.IsMatch(Found.Name) then Continue;
        var Item: TCacheFile;
        Item.Path   := TPath.Combine(ADir, Found.Name);
        Item.Written:= TicksOf(Found.FindData.ftLastWriteTime);
        var IsEntry: Boolean:= EndsStr(ENTRY_EXT, Found.Name);
        var Days: Integer:= if IsEntry then KEEP_DAYS else TMP_KEEP_DAYS;
        if Item.Written < ANow - Days * TICKS_PER_DAY then Drop.Add(Item)
        else if IsEntry then Kept.Add(Item);
      until System.SysUtils.FindNext(Found) <> 0;
    finally
      System.SysUtils.FindClose(Found);
    end;
    var ByAge: IComparer<TCacheFile>:= TComparer<TCacheFile>.Construct(
      function(const L, R: TCacheFile): Integer
      begin
        Result:= CompareValue(L.Written, R.Written);
      end);
    Drop.Sort(ByAge);
    Kept.Sort(ByAge);
    for var I: Integer:= 0 to Kept.Count - KEEP_ENTRIES - 1 do Drop.Add(Kept[I]);
    Result:= Drop.ToArray;
  finally
    Kept.Free;
    Drop.Free;
  end;
end;

{ Keeps the folder within its limits. Safe beside other runs: the lock file lets one sweep run at a time and at most one per
  SWEEP_EVERY_MINUTES; a file somebody reads stays; an entry dropped just after another run wrote it is a miss, never a
  wrong answer. Says nothing and never raises: a sweep is housekeeping. }
procedure SweepOldEntries(const ADir: string);
begin
  var LockPath: string:= TPath.Combine(ADir, LOCK_FILE);
  var NowUtc: TDateTime:= TTimeZone.Local.ToUniversalTime(Now);
  var Stamp: TFileTime;
  GetSystemTimeAsFileTime(Stamp);
  try
    if TFile.Exists(LockPath) and (TFile.GetLastWriteTimeUtc(LockPath) > IncMinute(NowUtc, -SWEEP_EVERY_MINUTES)) then Exit;
    var Lock: THandle:= CreateFile(PChar(LockPath), GENERIC_WRITE, 0, nil, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
    if Lock = INVALID_HANDLE_VALUE then Exit; { another run sweeps }
    try
      SetFileTime(Lock, nil, nil, @Stamp);
      var Watch: TStopwatch:= TStopwatch.StartNew;
      for var Item: TCacheFile in EntriesToDrop(ADir, TicksOf(Stamp)) do
      begin
        if Watch.ElapsedMilliseconds > SWEEP_BUDGET_MS then Break;
        Winapi.Windows.DeleteFile(PChar(Item.Path));
      end;
    finally
      CloseHandle(Lock);
    end;
  except  // dl:ok try-except-swallowed@2bb3 -- REVIEWED 2026-12-25 (SIBLING28): cleaning is optional, the next sweep tries again
    on E: Exception do Exit; { a folder that cannot be listed: the next sweep tries again }
  end;
end;

class function TRuleCache.Save(const AProjectDb: string; const AEntry: TRuleCacheEntry; out AWhy: string): Boolean;
begin
  Result:= False;
  AWhy  := '';
  var Path: string:= PathFor(AProjectDb);
  if Path = '' then
  begin
    AWhy:= 'no cache directory (LOCALAPPDATA unset)';
    Exit;
  end;
  var O: TJSONObject:= TJSONObject.Create;
  try
    O.AddPair('format', TJSONNumber.Create(CACHE_FORMAT));
    var K: TJSONObject:= TJSONObject.Create;
    O.AddPair('key', K);
    K.AddPair('engine' , AEntry.Key.Engine );
    K.AddPair('project', AEntry.Key.Project);
    K.AddPair('library', AEntry.Key.LibraryDb);
    var R: TJSONArray:= TJSONArray.Create;
    O.AddPair('rules', R);
    for var Id: string in AEntry.RuleIds do R.Add(Id);
    var A: TJSONArray:= TJSONArray.Create;
    O.AddPair('findings', A);
    for var F: TLintFinding in AEntry.Findings do A.AddElement(FindingToJson(F));
    { ATOMIC: a concurrent reader sees the old complete file or the new complete
      file, never half of one (AC15). Two racing writers are harmless -- each
      verified its key before writing, and the last rename wins. }
    var Tmp: string:= Path + '.tmp-' + IntToStr(GetCurrentProcessId);
    try
      CreateFolderIfMissing(ExtractFileDir(Path));
      var IsNew: Boolean:= not TFile.Exists(Path);
      TFile.WriteAllText(Tmp, O.ToJSON, TEncoding.UTF8);
      if not MoveFileEx(PChar(Tmp), PChar(Path), MOVEFILE_REPLACE_EXISTING) then
      begin
        AWhy:= 'rename failed: ' + SysErrorMessage(GetLastError);
        if not DeleteFile(PChar(Tmp)) then AWhy:= AWhy + ' (temp file left: ' + Tmp + ')';
        Exit;
      end;
      Result:= True;
      if IsNew then SweepOldEntries(ExtractFileDir(Path)); { only a new entry makes the folder grow }
    except
      { Not writing a cache costs one slow lint later and nothing else; the
        caller prints AWhy as `rule-cache: skipped (<why>)`. }
      on E: Exception do
      begin
        AWhy:= 'write failed: ' + E.Message;
        if not DeleteFile(PChar(Tmp)) then AWhy:= AWhy + ' (temp file left: ' + Tmp + ')';
        Result:= False;
      end;
    end;
  finally
    O.Free;
  end;
end;

end.
