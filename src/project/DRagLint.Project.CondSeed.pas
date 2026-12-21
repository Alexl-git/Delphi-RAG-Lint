unit DRagLint.Project.CondSeed;

// 1.70 LIBSPEED: the seed cache of the conditional library copies (DRagLint.Project.CondSelect).
//
// A small project that resolves against a library gets copies of a few RTL units, and those copies
// cost 30 times the project: CircularDemo (12 files) parsed and resolved 94 500 refs, 94 000 of them
// in 6 RTL units, the same ones with the same result for every project with the same defines. The
// first such run writes the copies' finished rows to a seed file; the next NEW index takes them
// from there and resolves its own files only.
//
// WHY THE ROWS ARE THE SAME
//   * parse rows: a function of the source bytes, the includes they resolve to, the defines and the engine.
//     All of them are in the key (AKeyBase + the copies + the library) or re-checked on the disk (VerifySeed:
//     the bytes of every copy and include, and where the run's search path would find each include).
//   * bindings: a copy's ref can depend on the project only through a NAME the project declares. Names that
//     are no types: the adopted run is a SCOPED calls pass over every project file, whose name scope
//     re-resolves each ref spelled like one of them (TSQLiteSymbolStore.AdoptResolvedRows) -- the rule every
//     incremental run relies on when a file is added. Types and units: ProjectNamesClear (CondSelect) asks
//     that no copy and no library unit the copies reach knows the name; otherwise the parse rows are used
//     and the whole calls pass runs.
//   * what the resolver shows every file -- the .dpr's uses and the unit scope names -- is in the key (ProgramView).
//   * ids: the rows are inserted behind the project's, moved by one offset per id space, which is where a
//     parse puts them.
//
// FAIL CLOSED: a table or an id column this unit does not know, a row of a copy that names a project row, a
// changed source, a missing cache folder, any exception -- each means "no seed" and the run works as before.
// DRAGLINT_COND_SEED=0 switches the cache off.
//
// All .pas source: strict 7-bit ASCII, CRLF line endings, no BOM.

interface

uses
  DRagLint.Core.Interfaces;

type
  /// <summary>What one index run does with the seed cache: built by the project-copy stage, finished by
  /// SaveCondSeed at the end of the run.</summary>
  TCondSeedPlan = record
    /// <summary>The seed file; '' = this run neither reads nor writes one.</summary>
    Path     : string;
    /// <summary>The copies in index order: a seed holds exactly these, in this order.</summary>
    CopyPaths: TArray<string>;
    /// <summary>The include search path of the run, in order: a seed is used only where each include its copies
    /// name is found in the same places.</summary>
    SearchPaths: TArray<string>;
    /// <summary>The rows came from the seed file (nothing to save).</summary>
    Loaded   : Boolean;
    /// <summary>No project type or unit name can reach a copy's bindings: they may be adopted, and saved.</summary>
    Clear    : Boolean;
    /// <summary>The loaded bindings were adopted: the calls pass is scoped to the project's own files.</summary>
    Adopted  : Boolean;
  end;

/// <summary>The seed file for a key, in the user's drag-lint cache folder.</summary>
/// <param name="AKeyBase">Everything outside the copies that shapes their rows: engine, resolver, fingerprint,
/// defines, options. '' = no seed.</param>
/// <param name="ALibraryDbs">The library indexes the run binds against; each enters with its size and time.</param>
/// <param name="ACopyPaths">The selected copies, in index order.</param>
/// <returns>The path; '' when the cache is off or has no folder.</returns>
function CondSeedPath(const AKeyBase: string; const ALibraryDbs, ACopyPaths: TArray<string>): string;

/// <summary>Inserts the copies' rows of APlan.Path into the store and sets APlan.Loaded.</summary>
/// <param name="AStore">A new index whose project files are parsed and which holds no copy yet; no open
/// transaction.</param>
/// <param name="APlan">Path and CopyPaths are read.</param>
/// <param name="ANames">Receives the names the project that wrote the seed declares (for AdoptResolvedRows).</param>
/// <param name="AFirstFileId">Receives files.id of the first copy; the others follow it.</param>
/// <param name="AWhy">Why nothing was loaded; '' when there is no seed file.</param>
/// <returns>True when every row is in; False leaves the store as it was.</returns>
function LoadCondSeed(const AStore: ISymbolStore; var APlan: TCondSeedPlan; out ANames: TArray<string>;
  out AFirstFileId: Int64; out AWhy: string): Boolean;

/// <summary>Writes the copies' finished rows to APlan.Path, after the calls and purity stages of a run that
/// parsed the copies itself.</summary>
/// <param name="AStore">The finished index; no open transaction.</param>
/// <param name="APlan">The stage's plan; nothing happens unless Path is set, Clear is True and Loaded False.</param>
/// <returns>One line for the log; '' when there was nothing to do.</returns>
/// <exception cref="ESeedRefused"><!-- drag-lint:auto exc -->the copy set moved during the run</exception>
/// <remarks>
/// Only when the copies outweigh the project's own refs: a big project pays the write for a small
/// share of its run. Keeps the newest KEEP_SEEDS files. Never raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.BuildPlanItem (DRagLint.CLI.pas), DRagLint.CLI.DoIndex (DRagLint.CLI.pas)</para>
/// <para>Calls: DRagLint.Project.CondSeed.PruneSeeds, DRagLint.Project.CondSeed.RangeOf, DRagLint.Project.CondSeed.RequireSelfContained, DRagLint.Project.CondSeed.ScalarOf, DRagLint.Project.CondSeed.SeedTables, DRagLint.Project.CondSeed.WriteSeedFile, DRagLint.Storage.SQLite.TSQLiteSymbolStore.GetConnection, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.Create/0, System.SysUtils.DeleteFile, System.SysUtils.Exception.Create/1, System.SysUtils.ExtractFilePath, System.SysUtils.Format/2</para>
/// <para>Returns: ''; Format('cond-seed: saved %d copy(ies), %d ref(s) for the next new index', [Length(APlan.CopyPaths), CopyRefs]); 'cond-seed: not saved (' + E.Message + ')'</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>SQL: reads MAIN.REFS</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Project.CondSeed.PruneSeeds"/>
/// <seealso cref="DRagLint.Project.CondSeed.RangeOf"/>
/// <seealso cref="DRagLint.Project.CondSeed.RequireSelfContained"/>
/// <seealso cref="DRagLint.Project.CondSeed.ScalarOf"/>
/// <seealso cref="DRagLint.Project.CondSeed.SeedTables"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SaveCondSeed(const AStore: ISymbolStore; const APlan: TCondSeedPlan): string;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Variants,
  System.Hash,
  System.StrUtils,
  System.DateUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Data.DB,
  FireDAC.Stan.Param,
  FireDAC.Comp.Client,
  DRagLint.Storage.SQLite;

const
  SEED_FORMAT   = 'cs-seed1';  // bump when the file's layout or the row set changes
  SEED_PREFIX   = 'copies-';
  SEED_EXT      = '.seed';
  KEEP_SEEDS    = 6;
  STALE_TMP_DAYS= 1;
  KEY_HEX_CHARS = 24;
  SEED_FILES    = 'seed_files'; // path, sha, hits: the copies and every include they name
  SEED_NAMES    = 'seed_names'; // what the writing project declares
  SEED_COPIES   = 'seed_copies'; // ordinal, path, id
  SEED_META     = 'seed_meta'; // schema_meta rows: the per-file ones of the copies, and the purity stage's inputs
  META_PURITY   = 'purity_inputs';

  { Tables a seed leaves out: global ones, and those a later stage of the same run writes whole. }
  SKIP_TABLES: array[0..26] of string = ('schema_meta', 'project_copies', 'closure_cache', 'compiler_findings', 'orm_links',
    'repo_copy', 'concept_fields', 'concept_links', 'concept_texts', 'fb_columns', 'fb_datasets', 'fb_enum_values',
    'fb_field_info', 'fb_relations', 'symbol_trigrams', 'symbol_names', 'symbol_search', 'dispatch_edges', 'classref_args', 'indirect_edges',
    'init_deps', 'pp_inc_variants', 'pp_inc_regions', SEED_FILES, SEED_NAMES, SEED_COPIES, SEED_META);

  { Id columns the schema declares without a REFERENCES clause. }
  EXTRA_IDS: array[0..3, 0..2] of string = (('data_flows', 'owner_id', 'symbols'), ('type_ancestors', 'ancestor_symbol_id', 'symbols'),
    ('type_ancestors', 'ancestor_file_id', 'files'), ('type_helpers', 'target_file_id', 'files'));

  { The key column of a table, first match. }
  KEY_COLS: array[0..3, 0..1] of string = (('file_id', 'files'), ('ref_id', 'refs'), ('symbol_id', 'symbols'), ('helper_symbol_id', 'symbols'));

type
  ESeedRefused = class(Exception);

  TSeedCol = record
    Name : string;
    Space: string; // the table whose ids the column holds; '' = a plain value
  end;

  TSeedTable = record
    Name    : string;
    KeyCol  : string;
    KeySpace: string;
    HasRowId: Boolean;
    Cols    : TArray<TSeedCol>;
  end;

  TIdRange = record
    Lo, Hi: Int64;
  end;

  TRanges = TDictionary<string, TIdRange>;

function ScalarOf(AConn: TFDConnection; const ASql: string): Int64;
begin
  var V: Variant:= AConn.ExecSQLScalar(ASql);  // dl:ok taint-sql-injection@074f -- REVIEWED 2026-12-16 LIBSPEED: callers pass constants and schema names only
  Result:= 0;
  if not VarIsNull(V) and not VarIsEmpty(V) then Result:= V;
end;

function TextRows(AConn: TFDConnection; const ASql: string): TArray<TArray<string>>;
var
  Q: TFDQuery;
begin
  Result:= nil;
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= AConn;
    Q.Open(ASql);
    while not Q.Eof do
    begin
      var Row: TArray<string>:= nil;
      for var I: Integer:= 0 to Q.FieldCount - 1 do Row:= Row + [Q.Fields[I].AsString];
      Result:= Result + [Row];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function CacheFolder: string;
begin
  var Local: string:= GetEnvironmentVariable('LOCALAPPDATA');
  Result:= if Local = '' then '' else TPath.Combine(Local, 'drag-lint\cache');
end;

// size | last write time: the cheap identity of a library index (it is read, never written, by this run).
function StatOf(const APath: string): string;
begin
  if not TFile.Exists(APath) or (TFile.GetSize(APath) = 0) then Exit('-'); { a reader leaves an empty -wal behind, or none }
  Result:= Format('%d|%d', [TFile.GetSize(APath), DateTimeToUnix(TFile.GetLastWriteTimeUtc(APath))]);
end;

// SHA-256 of the file as it is now; '-' when there is none (an include that resolves to nothing).
function ShaOf(const APath: string): string;
begin
  Result:= if TFile.Exists(APath) then THashSHA2.GetHashStringFromFile(APath) else '-';
end;

// The files an include of that name could be taken from on this search path: the bare name and the name with its
// folder (an {$I sub\x.inc} is stored resolved). No such file in both runs means the include came, and comes, from
// the host's own folder, which is the copy's, not the project's.
function IncludeHits(const AInclude: string; const ASearchPaths: TArray<string>): string;
begin
  Result:= '';
  var Base: string:= ExtractFileName(AInclude);
  var Sub : string:= TPath.Combine(ExtractFileName(ExtractFileDir(AInclude)), Base);
  for var D: string in ASearchPaths do
    for var N: string in [Base, Sub] do
    begin
      var P: string:= TPath.Combine(D, N);
      if TFile.Exists(P) then Result:= Result + LowerCase(P) + ';';
    end;
end;

function CondSeedPath(const AKeyBase: string; const ALibraryDbs, ACopyPaths: TArray<string>): string;
begin
  var Dir: string:= CacheFolder;
  if (AKeyBase = '') or (Dir = '') or (Length(ACopyPaths) = 0) or (GetEnvironmentVariable('DRAGLINT_COND_SEED') = '0') then Exit('');
  var Key: TStringList:= TStringList.Create;
  try
    Key.Add(SEED_FORMAT);
    Key.Add(AKeyBase);
    for var D: string in ALibraryDbs do Key.Add(LowerCase(ExpandFileName(D)) + '|' + StatOf(D) + '|' + StatOf(D + '-wal'));
    for var P: string in ACopyPaths do Key.Add(LowerCase(P));
    Result:= TPath.Combine(Dir, SEED_PREFIX + Copy(THashSHA2.GetHashString(Key.Text), 1, KEY_HEX_CHARS) + SEED_EXT);
  finally
    Key.Free;
  end;
end;

function SpaceOf(const ATable, ACol: string; const AFks: TArray<TArray<string>>): string;
const
  FK_TABLE = 2; // PRAGMA foreign_key_list: id, seq, table, from, ...
  FK_FROM  = 3;
begin
  for var Fk: TArray<string> in AFks do
    if SameText(Fk[FK_FROM], ACol) then Exit(LowerCase(Fk[FK_TABLE]));
  for var I: Integer:= Low(EXTRA_IDS) to High(EXTRA_IDS) do
    if SameText(EXTRA_IDS[I, 0], ATable) and SameText(EXTRA_IDS[I, 1], ACol) then Exit(EXTRA_IDS[I, 2]);
  if SameText(ACol, 'id') then Exit(LowerCase(ATable));
  if EndsText('_id', ACol) then raise ESeedRefused.CreateFmt('unknown id column %s.%s', [ATable, ACol]);
  Result:= '';
end;

// The tables a seed carries, files / symbols / refs first (the others reference them).
function SeedTables(AConn: TFDConnection): TArray<TSeedTable>;
const
  COL_NAME = 1; // PRAGMA table_info: cid, name, ...
  HEAD: array[0..2] of string = ('files', 'symbols', 'refs');
begin
  Result:= nil;
  var Rest: TArray<TSeedTable>:= nil;
  SetLength(Result, Length(HEAD));
  for var T: TArray<string> in TextRows(AConn, 'SELECT name, sql FROM main.sqlite_master WHERE type = ''table'' ORDER BY name') do
  begin
    var Nm: string:= LowerCase(T[0]);
    if StartsText('sqlite_', Nm) or ContainsText(Nm, '_fts') or MatchText(Nm, SKIP_TABLES) then Continue;
    var Tab: TSeedTable:= Default(TSeedTable);
    Tab.Name    := Nm;
    Tab.HasRowId:= not ContainsText(T[1], 'WITHOUT ROWID');
    var Fks: TArray<TArray<string>>:= TextRows(AConn, 'SELECT * FROM pragma_foreign_key_list(' + QuotedStr(Nm) + ')');
    for var C: TArray<string> in TextRows(AConn, 'SELECT * FROM pragma_table_info(' + QuotedStr(Nm) + ')') do
    begin
      var Col: TSeedCol;
      Col.Name := C[COL_NAME];
      Col.Space:= SpaceOf(Nm, Col.Name, Fks);
      Tab.Cols := Tab.Cols + [Col];
    end;
    if Nm = 'files' then
    begin
      Tab.KeyCol  := 'id';
      Tab.KeySpace:= 'files';
    end;
    for var I: Integer:= Low(KEY_COLS) to High(KEY_COLS) do
      for var Col: TSeedCol in Tab.Cols do
        if (Tab.KeyCol = '') and SameText(Col.Name, KEY_COLS[I, 0]) then
        begin
          Tab.KeyCol  := KEY_COLS[I, 0];
          Tab.KeySpace:= KEY_COLS[I, 1];
        end;
    if Tab.KeyCol = '' then raise ESeedRefused.CreateFmt('unknown table %s', [Nm]);
    var At: Integer:= IndexText(Nm, HEAD);
    if At >= 0 then Result[At]:= Tab else Rest:= Rest + [Tab];
  end;
  Result:= Result + Rest;
end;

function KeyPredicate(const ATab: TSeedTable; ARanges: TRanges): string;
begin
  var R: TIdRange:= ARanges[ATab.KeySpace];  // dl:ok dictionary-get-without-check@abef -- REVIEWED 2026-12-16 LIBSPEED: KeySpace is one of KEY_COLS' three spaces, all added by SaveCondSeed; a miss raises and means no seed
  Result:= Format('%s BETWEEN %d AND %d', [ATab.KeyCol, R.Lo, R.Hi]);
end;

// The id range of the copies in ATable; raises unless it is gap-free and holds copies only.
function RangeOf(AConn: TFDConnection; const ATable, APredicate: string): TIdRange;
begin
  var R: TArray<string>:= TextRows(AConn, Format('SELECT COALESCE(MIN(id), 1), COALESCE(MAX(id), 0), COUNT(*) FROM main.%s WHERE %s',
    [ATable, APredicate]))[0];
  Result.Lo:= StrToInt64(R[0]);
  Result.Hi:= StrToInt64(R[1]);
  if Result.Hi - Result.Lo + 1 <> StrToInt64(R[2]) then raise ESeedRefused.CreateFmt('the copies'' %s ids have gaps', [ATable]);
end;

// Every id column of a copy's row names a row of a copy: a seed must stand on its own.
procedure RequireSelfContained(AConn: TFDConnection; const ATab: TSeedTable; ARanges: TRanges);
begin
  var Bad: string:= '';
  for var C: TSeedCol in ATab.Cols do
  begin
    if C.Space = '' then Continue;
    var R: TIdRange;
    var Test: string:= if ARanges.TryGetValue(C.Space, R) then Format('(%s > 0 AND %0:s NOT BETWEEN %d AND %d)', [C.Name, R.Lo, R.Hi])
                       else C.Name + ' IS NOT NULL'; { ids of a table a seed leaves out }
    Bad:= Bad + (if Bad = '' then '' else ' OR ') + Test;
  end;
  if Bad = '' then Exit;
  var N: Int64:= ScalarOf(AConn, Format('SELECT COUNT(*) FROM main.%s WHERE %s AND (%s)', [ATab.Name, KeyPredicate(ATab, ARanges), Bad])); // one aggregate per table of the schema
  if N > 0 then raise ESeedRefused.CreateFmt('%d row(s) of %s name a row outside the copies', [N, ATab.Name]);
end;

procedure WriteSeedHeader(AConn: TFDConnection; const APlan: TCondSeedPlan; const AFiles: TIdRange);
const
  ADD_FILE = 'INSERT INTO seed.' + SEED_FILES + ' (path, sha, hits) VALUES (?, ?, ?)';
  ADD_COPY = 'INSERT INTO seed.' + SEED_COPIES + ' (ordinal, path, id) SELECT ?, path, id FROM main.files WHERE path = ?';
begin
  AConn.ExecSQL(Format('CREATE TABLE seed.%s (ordinal INTEGER PRIMARY KEY, path TEXT NOT NULL, id INTEGER NOT NULL)', [SEED_COPIES]));
  AConn.ExecSQL(Format('CREATE TABLE seed.%s (path TEXT NOT NULL, sha TEXT NOT NULL, hits TEXT NOT NULL)', [SEED_FILES]));
  AConn.ExecSQL(Format('CREATE TABLE seed.%s AS SELECT DISTINCT lower(name) AS name FROM main.symbols ' +
    'WHERE file_id NOT BETWEEN %d AND %d AND kind NOT IN (''local_var'', ''param'')', [SEED_NAMES, AFiles.Lo, AFiles.Hi]));
  { file_ancestors:<path>, file_includes:<path>; purity_inputs lets the purity stage keep the copies' verdicts
    when its other inputs are the ones these were reached with -- it compares the value itself }
  AConn.ExecSQL(Format('CREATE TABLE seed.%s AS SELECT m.key, m.value FROM main.schema_meta m WHERE m.key = ''%s'' OR EXISTS ' +
    '(SELECT 1 FROM main.files f WHERE f.id BETWEEN %d AND %d AND m.key LIKE ''file%%'' AND substr(m.key, instr(m.key, '':'') + 1) = lower(f.path))',
    [SEED_META, META_PURITY, AFiles.Lo, AFiles.Hi]));
  var Sources: TArray<string>:= APlan.CopyPaths;
  for var T: string in ['file_includes', 'file_includes_inactive'] do
    for var R: TArray<string> in TextRows(AConn, Format('SELECT DISTINCT inc_path FROM main.%s WHERE file_id BETWEEN %d AND %d',
      [T, AFiles.Lo, AFiles.Hi])) do
      Sources:= Sources + [R[0]];
  for var S: string in Sources do
    AConn.ExecSQL(ADD_FILE, [S, ShaOf(S), if MatchText(S, APlan.CopyPaths) then '' else IncludeHits(S, APlan.SearchPaths)]);  // dl:ok query-in-loop@1b35 -- REVIEWED 2026-12-16 LIBSPEED: one row per copied unit and include (1-200)
  for var I: Integer:= 0 to High(APlan.CopyPaths) do AConn.ExecSQL(ADD_COPY, [I, APlan.CopyPaths[I]]);  // dl:ok query-in-loop@f3ba -- REVIEWED 2026-12-16 LIBSPEED: one row per copied unit (1-100)
  if ScalarOf(AConn, Format('SELECT COUNT(*) FROM seed.' + SEED_COPIES + ' WHERE id <> ordinal + %d', [AFiles.Lo])) > 0 then
    raise ESeedRefused.Create('the copies'' file ids are not in copy order');
end;
// Drops all but the newest KEEP_SEEDS seeds, and what a killed writer left behind.
procedure PruneSeeds(const AFolder: string);
begin
  for var T: string in TDirectory.GetFiles(AFolder, SEED_PREFIX + '*' + SEED_EXT + '.*') do
    if TFile.GetLastWriteTimeUtc(T) < IncDay(TTimeZone.Local.ToUniversalTime(Now), -STALE_TMP_DAYS) then System.SysUtils.DeleteFile(T);
  var Files: TArray<string>:= TDirectory.GetFiles(AFolder, SEED_PREFIX + '*' + SEED_EXT);
  TArray.Sort<string>(Files, TComparer<string>.Construct(
    function(const L, R: string): Integer
    begin
      Result:= CompareDateTime(TFile.GetLastWriteTimeUtc(R), TFile.GetLastWriteTimeUtc(L));
    end));
  for var I: Integer:= KEEP_SEEDS to High(Files) do System.SysUtils.DeleteFile(Files[I]); { in use by another run: stays }
end;

// Writes header and tables into ATmp, attached as `seed` for the length of the call.
procedure WriteSeedFile(AConn: TFDConnection; const ATmp: string; const APlan: TCondSeedPlan; ARanges: TRanges;
  const ATables: TArray<TSeedTable>);

  procedure Fill;
  begin
    AConn.StartTransaction;
    try
      WriteSeedHeader(AConn, APlan, ARanges['files']);  // dl:ok dictionary-get-without-check@de5c -- REVIEWED 2026-12-16 LIBSPEED: SaveCondSeed, the one caller, added the key first
      for var T: TSeedTable in ATables do
        AConn.ExecSQL(Format('CREATE TABLE seed.%s AS SELECT * FROM main.%0:s WHERE %s%s',  // dl:ok query-in-loop@f241 -- REVIEWED 2026-12-16 LIBSPEED: one CREATE TABLE AS per table of the schema, each moving the whole set
          [T.Name, KeyPredicate(T, ARanges), IfThen(T.HasRowId, ' ORDER BY rowid', '')]));
      AConn.Commit;
    except
      AConn.Rollback;
      raise;
    end;
  end;

begin
  System.SysUtils.DeleteFile(ATmp); { a leftover of a killed run with this process id }
  AConn.ExecSQL('ATTACH DATABASE ' + QuotedStr(ATmp) + ' AS seed');
  try
    TextRows(AConn, 'PRAGMA seed.journal_mode = OFF'); { a scratch file until it is renamed; this pragma answers a row }
    AConn.ExecSQL('PRAGMA seed.synchronous = OFF');
    Fill;
  finally
    AConn.ExecSQL('DETACH DATABASE seed');
  end;
end;

function SaveCondSeed(const AStore: ISymbolStore; const APlan: TCondSeedPlan): string;
var
  Conn   : TFDConnection;
  Ranges : TRanges;
  Tmp    : string;
begin
  Result:= '';
  if (APlan.Path = '') or APlan.Loaded or not APlan.Clear or (Length(APlan.CopyPaths) = 0) then Exit;
  Conn  := (AStore as TSQLiteSymbolStore).GetConnection;
  Tmp   := Format('%s.%d', [APlan.Path, GetCurrentProcessId]);
  Ranges:= TRanges.Create;
  try
    try
      Ranges.Add('files', RangeOf(Conn, 'files', 'id IN (SELECT file_id FROM main.project_copies)'));
      var F: TIdRange:= Ranges['files'];
      if F.Hi - F.Lo + 1 <> Length(APlan.CopyPaths) then raise ESeedRefused.Create('the copy set moved during the run');
      var Own: string:= Format('file_id BETWEEN %d AND %d', [F.Lo, F.Hi]);
      for var T: string in ['symbols', 'refs', 'string_literals', 'unit_uses', 'di_bindings'] do Ranges.Add(T, RangeOf(Conn, T, Own));
      var CopyRefs: Int64:= Ranges['refs'].Hi - Ranges['refs'].Lo + 1;
      if ScalarOf(Conn, 'SELECT COUNT(*) FROM main.refs') > 2 * CopyRefs then Exit; { the project outweighs its copies }
      var Tables: TArray<TSeedTable>:= SeedTables(Conn);
      for var T: TSeedTable in Tables do RequireSelfContained(Conn, T, Ranges);
      TDirectory.CreateDirectory(ExtractFilePath(APlan.Path));
      WriteSeedFile(Conn, Tmp, APlan, Ranges, Tables);
      System.SysUtils.DeleteFile(APlan.Path); { the one just refused, if any }
      TFile.Move(Tmp, APlan.Path);
      PruneSeeds(ExtractFilePath(APlan.Path));
      Result:= Format('cond-seed: saved %d copy(ies), %d ref(s) for the next new index', [Length(APlan.CopyPaths), CopyRefs]);
    except
      on E: Exception do
      begin
        Result:= 'cond-seed: not saved (' + E.Message + ')';
        System.SysUtils.DeleteFile(Tmp);
      end;
    end;
  finally
    Ranges.Free;
  end;
end;

procedure VerifySeed(AConn: TFDConnection; const APlan: TCondSeedPlan);
begin
  var Copies: TArray<TArray<string>>:= TextRows(AConn, Format('SELECT path FROM seed.%s ORDER BY ordinal', [SEED_COPIES]));
  if Length(Copies) <> Length(APlan.CopyPaths) then raise ESeedRefused.Create('another copy set');
  for var I: Integer:= 0 to High(Copies) do
    if not SameText(Copies[I][0], APlan.CopyPaths[I]) then raise ESeedRefused.Create('another copy set');
  for var R: TArray<string> in TextRows(AConn, 'SELECT path, sha, hits FROM seed.' + SEED_FILES) do
  begin
    if ShaOf(R[0]) <> R[1] then raise ESeedRefused.CreateFmt('%s changed on disk', [R[0]]);
    if not MatchText(R[0], APlan.CopyPaths) and (IncludeHits(R[0], APlan.SearchPaths) <> R[2]) then
      raise ESeedRefused.CreateFmt('the search path finds %s elsewhere', [ExtractFileName(R[0])]);
  end;
end;

function LoadCondSeed(const AStore: ISymbolStore; var APlan: TCondSeedPlan; out ANames: TArray<string>;
  out AFirstFileId: Int64; out AWhy: string): Boolean;
const
  ADD_META = 'INSERT OR REPLACE INTO main.schema_meta (key, value) SELECT key, value FROM seed.' + SEED_META;
var
  Conn   : TFDConnection;
  Offsets: TDictionary<string, Int64>;

  // The offset that puts ASpace's rows right behind the rows already there, as a parse would.
  function OffsetOf(const ASpace: string): Int64;
  begin
    if Offsets.TryGetValue(ASpace, Result) then Exit;
    Result:= ScalarOf(Conn, 'SELECT COALESCE(MAX(id), 0) + 1 FROM main.' + ASpace) -
             ScalarOf(Conn, 'SELECT COALESCE(MIN(id), 1) FROM seed.' + ASpace);
    Offsets.Add(ASpace, Result);
  end;

  procedure CopyTable(const ATab: TSeedTable);
  begin
    var Cols: string:= '';
    var Vals: string:= '';
    for var C: TSeedCol in ATab.Cols do
    begin
      Cols:= Cols + (if Cols = '' then '' else ', ') + C.Name;
      Vals:= Vals + (if Vals = '' then '' else ', ') +
        (if (C.Space = '') or (IndexText(C.Space, ['pp_inc_variants']) >= 0) then C.Name
         else Format('CASE WHEN %s > 0 THEN %0:s + (%d) ELSE %0:s END', [C.Name, OffsetOf(C.Space)]));
    end;
    Conn.ExecSQL(Format('INSERT INTO main.%s (%s) SELECT %s FROM seed.%0:s ORDER BY rowid', [ATab.Name, Cols, Vals]));  // dl:ok sql-injection-format@eb73, taint-sql-injection@eb73 -- REVIEWED 2026-12-16 LIBSPEED: table and column names read from this database's own schema, offsets are Int64; REVIEWED 2026-12-17 INT-170: the command line reaches only the DB path; table and column names come from the seed database schema, offsets are Int64
  end;

  procedure InsertAll(const ATables: TArray<TSeedTable>);
  begin
    Conn.StartTransaction;
    try
      { 2.0 FACTSPEED: the copied symbols would leave it short; absent, the walk's end or the next Migrate fills it }
      Conn.ExecSQL('DROP TABLE IF EXISTS main.symbol_names');
      for var T: TSeedTable in ATables do CopyTable(T);  // dl:ok query-in-loop@7a71 -- REVIEWED 2026-12-16 LIBSPEED: one INSERT..SELECT per table of the schema (about 45), each moving the whole set
      Conn.ExecSQL(ADD_META);
      Conn.Commit;
    except
      Conn.Rollback;
      raise;
    end;
  end;

begin
  Result      := False;
  ANames      := nil;
  AFirstFileId:= 0;
  AWhy        := '';
  if (APlan.Path = '') or not TFile.Exists(APlan.Path) then Exit;
  Conn   := (AStore as TSQLiteSymbolStore).GetConnection;
  Offsets:= TDictionary<string, Int64>.Create;
  try
    try
      Conn.ExecSQL('ATTACH DATABASE ' + QuotedStr(APlan.Path) + ' AS seed');
      try
        VerifySeed(Conn, APlan);
        InsertAll(SeedTables(Conn));
        for var R: TArray<string> in TextRows(Conn, 'SELECT name FROM seed.' + SEED_NAMES) do ANames:= ANames + [R[0]];
        AFirstFileId:= ScalarOf(Conn, Format('SELECT id FROM seed.%s WHERE ordinal = 0', [SEED_COPIES])) + Offsets['files'];
      finally
        Conn.ExecSQL('DETACH DATABASE seed');
      end;
      TFile.SetLastWriteTimeUtc(APlan.Path, TTimeZone.Local.ToUniversalTime(Now)); { PruneSeeds keeps what is used }
      APlan.Loaded:= True;
      Result:= True;
    except
      on E: Exception do AWhy:= E.Message;
    end;
  finally
    Offsets.Free;
  end;
end;

end.