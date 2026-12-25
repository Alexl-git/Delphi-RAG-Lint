unit DLT.Ps2613.GoldenStore;

/// <summary>Golden ROW-IDENTITY harness for storage changes: two index stores (or two engines indexing one frozen corpus) must hold the same rows in every table. Delphi port of golden_store_diff.ps1 and golden_store_corpus.ps1 (2.6 PS26-13).</summary>
/// <remarks>Comparison, per table of sqlite_master (union of both stores):
/// surrogate ids are remapped to content keys (files = path; symbols = path, position, kind, qualified name; refs = path, range, kind, name; fb_relations = name) along the declared foreign keys plus the implicit ones of IMPLICIT_FK; a table's own "id" primary key is dropped; an id that points nowhere reads &lt;dangling&gt;.
/// Masked: columns ending in _at, _at_unix, _at_fingerprint; unix times and (unless KeepVersionStamps) version stamps inside schema_meta.
/// FTS5 tables are compared through fts5vocab and their shadow tables skipped; "~schema" compares sqlite_master itself.
/// Rows are rendered as TAB-separated text, sorted ordinally and compared as multisets.
/// The small corpus is a zip of the 193 Delphi sources of commit 4f1aa886e, so no git call is needed; only the full corpus asks git for that commit; SQLite is the engine's own sqlite3.dll.
/// One instance per thread; no real DB is ever opened for writing.</remarks>

interface

uses
  System.SysUtils;

const
  /// <summary>Store name of the fresh index engine A wrote (TGoldenHarness.Store).</summary>
  GOLDEN_FRESH_A = 'fresh\a';
  /// <summary>Store name of the store engine A re-indexed in place (TGoldenHarness.Store).</summary>
  GOLDEN_INPLACE_A = 'inplace\a';

type
  /// <summary>A harness, engine or SQLite error: the comparison has no verdict.</summary>
  EGoldenStore = class(Exception);

  /// <summary>Verdict of one store comparison.</summary>
  TGoldenResult = record
    /// <summary>Names of the tables that differ (rows or column set), ordinal order.</summary>
    Differ: TArray<string>;
    /// <summary>Tables compared, FTS vocabularies and ~schema included.</summary>
    Tables: Integer;
    /// <summary>Rows compared on side A.</summary>
    RowsA: Int64;
    /// <summary>Rows compared on side B.</summary>
    RowsB: Int64;
    /// <summary>Rows changed by the perturbation or renumbering of side B (0 = none was asked).</summary>
    Changed: Integer;
    /// <summary>One line per differing table, with its first differing rows.</summary>
    Detail: string;
    /// <summary>Whether no table differs.</summary>
    /// <returns>True when both stores hold the same rows.</returns>
    function Identical: Boolean;
    /// <summary>The verdict as one line, e.g. "IDENTICAL (72 tables, 180756 rows)", followed by Detail.</summary>
    /// <returns>The text.</returns>
    function Show: string;
  end;

  /// <summary>What Compare does to a copy of store B first.</summary>
  TGoldenMutation = record
    /// <summary>SQL run on the copy ('' = none); it must change a row.</summary>
    Sql: string;
    /// <summary>Shift every files / symbols / refs id and every reference to it: content is unchanged, so the verdict must stay identical.</summary>
    Renumber: Boolean;
    /// <summary>A mutation that runs SQL.</summary>
    /// <param name="pSql">The statement.</param>
    /// <returns>The mutation.</returns>
    class function BySql(const pSql: string): TGoldenMutation; static;
    /// <summary>The id-renumbering mutation.</summary>
    /// <returns>The mutation.</returns>
    class function Renumbered: TGoldenMutation; static;
  end;

  /// <summary>One harness run in one working folder.</summary>
  TGoldenHarness = class  // dl:ok high-response@8d5f -- REVIEWED 2026-12-24 INTPS26: one harness holds the whole golden run (unpack, index, edit, compare); a split would only move the same calls between two classes
  strict private
    FWork: string;
    FExeA: string;
    FExeB: string;
    FDll: string;
    FEdits: string;
    FCorpusSrc: string;
    FRoot: string;
    FDepth: string;
    FKeepVersionStamps: Boolean;
    function Seal: string;
    procedure WriteManifest;
    procedure RestoreCorpus;
    procedure IndexPair(const pDbA, pDbB: string);
  public
    /// <summary>Prepares a run; nothing is started yet.</summary>
    /// <param name="pWork">An existing, empty working folder; everything is written below it.</param>
    /// <param name="pExeA">The base engine; its folder holds sqlite3.dll.</param>
    /// <param name="pExeB">The changed engine (the same exe = self-check).</param>
    constructor Create(const pWork, pExeA, pExeB: string);
    /// <summary>Unpacks the frozen corpus, stamps every file with the commit time and writes corpus.manifest.txt.</summary>
    /// <param name="pZip">The corpus zip.</param>
    /// <returns>SHA-256 of the manifest ("&lt;sha256&gt; &lt;path&gt;" per file, ordinal order, CRLF), lower case.</returns>
    function UnpackCorpus(const pZip: string): string;
    /// <summary>Builds the full corpus (about 1550 files: the whole engine and the form-heavy fixtures) from commit 4f1aa886e with git archive; minutes per index, on demand only.</summary>
    /// <param name="pRepo">The repository root.</param>
    /// <returns>SHA-256 of the manifest, as UnpackCorpus.</returns>
    /// <exception cref="EGoldenStore">git archive failed.</exception>
    function UnpackFullCorpus(const pRepo: string): string;
    /// <summary>Uses a copy of any source folder as the corpus instead.</summary>
    /// <param name="pDir">The folder.</param>
    procedure CopyCorpus(const pDir: string);
    /// <summary>Indexes the pristine corpus with A and with B into new stores and compares them.</summary>
    /// <returns>The verdict.</returns>
    /// <exception cref="EGoldenStore">An engine failed or a store cannot be read.</exception>
    function Fresh: TGoldenResult;
    /// <summary>Applies the fixed edit set to the corpus, re-indexes two copies of the fresh A store in place (one with A, one with B) and compares them.</summary>
    /// <returns>The verdict.</returns>
    /// <exception cref="EGoldenStore">An engine failed or a store cannot be read.</exception>
    /// <remarks>Call after Fresh.</remarks>
    function InPlace: TGoldenResult;
    /// <summary>Compares two stores; a mutation is applied to a copy of B, never to B.</summary>
    /// <param name="pDbA">Store A.</param>
    /// <param name="pDbB">Store B.</param>
    /// <param name="pTag">Name of the result folder below the working folder (diff files, the copy of B).</param>
    /// <param name="pMutation">What to do to the copy of B; Default(TGoldenMutation) = nothing.</param>
    /// <returns>The verdict.</returns>
    /// <exception cref="EGoldenStore">A store cannot be read, or the mutation changed no row (a void control).</exception>
    function Compare(const pDbA, pDbB, pTag: string; const pMutation: TGoldenMutation): TGoldenResult;
    /// <summary>First column of the first row of a query.</summary>
    /// <param name="pDb">Store file (opened read-only).</param>
    /// <param name="pSql">The query.</param>
    /// <returns>The value as text; '' when there is no row.</returns>
    /// <exception cref="EGoldenStore">The store cannot be read.</exception>
    function Scalar(const pDb, pSql: string): string;
    /// <summary>Path of a store of this run.</summary>
    /// <param name="pName">fresh\a, fresh\b, inplace\base, inplace\a or inplace\b.</param>
    /// <returns>The absolute path.</returns>
    function Store(const pName: string): string;
    /// <summary>The in-place edits as "kind count" pairs, e.g. "add 1, addproc 6, touch 7"; '' before InPlace.</summary>
    property Edits: string read FEdits;
    /// <summary>Folder prefix cut from every text cell before the compare; the corpus of this run unless set. Set it to the indexed folder when two stores from elsewhere are compared.</summary>
    property Root: string read FRoot write FRoot;
    /// <summary>Depth switch of every index run: --deep (usage refs are recorded), --shallow, or '' = the engine's default for a folder.</summary>
    property Depth: string read FDepth write FDepth;
    /// <summary>Compare the version stamps of schema_meta (fingerprints, grammar DLLs, derived stamps) instead of masking them.</summary>
    property KeepVersionStamps: Boolean read FKeepVersionStamps write FKeepVersionStamps;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.DateUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Hash,
  System.IOUtils,
  System.Math,
  System.RegularExpressions,
  System.StrUtils,
  System.Zip,
  DLT.Process;

const
  SQLITE_ROW = 100;
  SQLITE_DONE = 101;
  SQLITE_INTEGER = 1;
  SQLITE_FLOAT = 2;
  SQLITE_TEXT = 3;
  SQLITE_BLOB = 4;
  OPEN_READONLY = 1;
  OPEN_READWRITE = 2;
  DOUBLE_DIGITS = 17; { digits that round-trip a Double }
  DIFF_LINES = 200; { rows per side written to a diff file }
  DETAIL_LINES = 3; { rows per side shown in the verdict }
  INDEX_TIMEOUT_MS = 1_800_000; { the full corpus takes minutes }
  SETTLE_MS = 1_100; { longer than one second of file time }
  LATIN1 = 28591; { byte-preserving code page }
  MISSING_TABLE = '<table missing>';
  DANGLING = '<dangling>';
  MANIFEST = 'corpus.manifest.txt';
  CORPUS_COMMIT = '4f1aa886e';
  VERSION_KEYS = '''indexer_fingerprint'',''resolver_fingerprint'',''grammar_dlls'',''purity_inputs'',''concept_derived_stamp_unix''';
  FILE_OF_X = 'coalesce((SELECT f.path FROM files f WHERE f.id = x.file_id), ''?'')';
  { content key of one row (alias x) of each table other tables point at }
  ENTITY_KEY: array [0 .. 3, 0 .. 1] of string = (
    ('files', 'x.path'),
    ('symbols', FILE_OF_X + ' || '':'' || coalesce(x.start_line, '''') || '':'' || coalesce(x.start_col, '''') || '':'' || coalesce(x.kind, '''')' +
      ' || '':'' || coalesce(x.qualified_name, x.name, '''') || coalesce('':v'' || x.inc_variant, '''')'),
    ('refs', FILE_OF_X + ' || '':'' || coalesce(x.start_line, '''') || '':'' || coalesce(x.start_col, '''') || ''-'' || coalesce(x.end_line, '''')' +
      ' || '':'' || coalesce(x.end_col, '''') || '':'' || coalesce(x.kind, '''') || '':'' || coalesce(x.name_text, '''') || coalesce('':v'' || x.inc_variant, '''')'),
    ('fb_relations', 'x.name'));
  { id columns the schema does not declare as foreign keys }
  IMPLICIT_FK: array [0 .. 4, 0 .. 1] of string = (
    ('data_flows.owner_id', 'symbols'),
    ('type_ancestors.ancestor_symbol_id', 'symbols'),
    ('type_ancestors.ancestor_file_id', 'files'),
    ('type_helpers.target_file_id', 'files'),
    ('indirect_edges.bind_file_id', 'files'));
  RENUMBER_OFFSET: array [0 .. 2, 0 .. 1] of string = (('files', '100000000'), ('symbols', '200000000'), ('refs', '300000000'));
  ADDED_UNIT = 'unit GoldenAdded;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TGoldenAdded = class'#13#10'  public'#13#10'    procedure Run;'#13#10 +
    '    function Twice(const pValue: Integer): Integer;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'procedure TGoldenAdded.Run;'#13#10'begin'#13#10 +
    '  Twice(21);'#13#10'end;'#13#10#13#10'function TGoldenAdded.Twice(const pValue: Integer): Integer;'#13#10'begin'#13#10'  Result := pValue * 2;'#13#10'end;'#13#10#13#10'end.'#13#10;

type
  TOpenFn = function(pFile: PAnsiChar; out pDb: Pointer; pFlags: Integer; pVfs: Pointer): Integer; cdecl;
  TExecFn = function(pDb: Pointer; pSql: PAnsiChar; pCallback, pArg, pErr: Pointer): Integer; cdecl;
  TPrepareFn = function(pDb: Pointer; pSql: PAnsiChar; pLen: Integer; out pStmt: Pointer; pTail: Pointer): Integer; cdecl;
  THandleFn = function(pHandle: Pointer): Integer; cdecl;
  TColIntFn = function(pStmt: Pointer; pCol: Integer): Integer; cdecl;
  TColInt64Fn = function(pStmt: Pointer; pCol: Integer): Int64; cdecl;
  TColDoubleFn = function(pStmt: Pointer; pCol: Integer): Double; cdecl;
  TColPtrFn = function(pStmt: Pointer; pCol: Integer): PAnsiChar; cdecl;
  TErrMsgFn = function(pDb: Pointer): PAnsiChar; cdecl;

  { one open SQLite file, through the sqlite3.dll beside the engine }
  TGoldenDb = class
  strict private
    FLib: HMODULE;
    FDb: Pointer;
    FFile: string;
    FExec: TExecFn;
    FPrepare: TPrepareFn;
    FStep: THandleFn;
    FFinalize: THandleFn;
    FClose: THandleFn;
    FChanges: THandleFn;
    FColCount: THandleFn;
    FColType: TColIntFn;
    FColBytes: TColIntFn;
    FColInt: TColInt64Fn;
    FColDouble: TColDoubleFn;
    FColText: TColPtrFn;
    FColBlob: TColPtrFn;
    FErrMsg: TErrMsgFn;
    function Proc(const pName: string): Pointer;
    procedure Fail(const pWhat, pSql: string); noreturn;
    function Cell(pStmt: Pointer; pCol: Integer; const pRoot: string): string;
  public
    constructor Create(const pDll, pFile: string; pFlags: Integer);
    destructor Destroy; override;
    { runs a script; the number of rows it changed }
    function Exec(const pSql: string): Integer;
    { all rows as TAB-separated text; pRoot is cut from every text cell }
    function Rows(const pSql: string; const pRoot: string = ''): TArray<string>;
  end;

  { one compared item: a table, an FTS vocabulary or ~schema }
  TDumpItem = record
    Prep: string;
    Sql: string;
    Header: string;
  end;

  TDumpPlan = TDictionary<string, TDumpItem>;

  { order = the positions 1, 3, 5, 7, 9 of a stride; form edits have their own stride }
  TEditKind = (ekTouch, ekAppend, ekShift, ekAddRoutine, ekDelete, ekForm);

  TEdit = record
    Kind: TEditKind;
    Path: string;
    Index: Integer;
  end;

{ TGoldenDb }

constructor TGoldenDb.Create(const pDll, pFile: string; pFlags: Integer);
begin
  inherited Create;
  FFile:= pFile;
  FLib:= LoadLibrary(PChar(pDll));
  if FLib = 0 then
    raise EGoldenStore.Create('cannot load ' + pDll);
  FExec:= Proc('sqlite3_exec');
  FPrepare:= Proc('sqlite3_prepare_v2');
  FStep:= Proc('sqlite3_step');
  FFinalize:= Proc('sqlite3_finalize');
  FClose:= Proc('sqlite3_close');
  FChanges:= Proc('sqlite3_total_changes');
  FColCount:= Proc('sqlite3_column_count');
  FColType:= Proc('sqlite3_column_type');
  FColBytes:= Proc('sqlite3_column_bytes');
  FColInt:= Proc('sqlite3_column_int64');
  FColDouble:= Proc('sqlite3_column_double');
  FColText:= Proc('sqlite3_column_text');
  FColBlob:= Proc('sqlite3_column_blob');
  FErrMsg:= Proc('sqlite3_errmsg');
  var Open: TOpenFn:= Proc('sqlite3_open_v2');
  if Open(PAnsiChar(UTF8String(pFile)), FDb, pFlags, nil) <> 0 then
    Fail('open', '');
end;

destructor TGoldenDb.Destroy;
begin
  if Assigned(FDb) then
    FClose(FDb);
  if FLib <> 0 then
    FreeLibrary(FLib);
  inherited;
end;

function TGoldenDb.Proc(const pName: string): Pointer;
begin
  Result:= GetProcAddress(FLib, PChar(pName));
  if not Assigned(Result) then
    raise EGoldenStore.Create('sqlite3.dll has no ' + pName);
end;

procedure TGoldenDb.Fail(const pWhat, pSql: string);
begin
  raise EGoldenStore.Create('sqlite ' + pWhat + ' failed: ' + UTF8ToString(FErrMsg(FDb)) + ' -- ' + FFile + ' ' + pSql);
end;

function TGoldenDb.Exec(const pSql: string): Integer;
begin
  if FExec(FDb, PAnsiChar(UTF8String(pSql)), nil, nil, nil) <> 0 then
    Fail('exec', pSql);
  Result:= FChanges(FDb);
end;

function TGoldenDb.Cell(pStmt: Pointer; pCol: Integer; const pRoot: string): string;  // dl:ok opaque-to-analysis@e138 -- REVIEWED 2026-12-24 SELFLZ26: the calls go through sqlite3.dll entry points bound at run time
begin
  case FColType(pStmt, pCol) of
    SQLITE_INTEGER: Result:= IntToStr(FColInt(pStmt, pCol));
    SQLITE_FLOAT: Result:= FloatToStrF(FColDouble(pStmt, pCol), ffGeneral, DOUBLE_DIGITS, 0, TFormatSettings.Invariant);
    SQLITE_TEXT:
      begin
        var Raw: RawByteString;
        var Text: PAnsiChar:= FColText(pStmt, pCol); { before column_bytes: it fixes the encoding }
        SetString(Raw, Text, FColBytes(pStmt, pCol));
        Result:= UTF8ToString(Raw);
        if (pRoot <> '') and Result.Contains('\') then
          Result:= ReplaceText(ReplaceText(Result, pRoot + '\', ''), pRoot, '<root>');
        if Result.IndexOfAny(['\', #9, #10, #13]) >= 0 then
          Result:= Result.Replace('\', '\\').Replace(#9, '\t').Replace(#10, '\n').Replace(#13, '\r');
      end;
    SQLITE_BLOB:
      begin
        var Blob: TBytes;
        SetLength(Blob, FColBytes(pStmt, pCol));
        if Length(Blob) > 0 then
          Move(FColBlob(pStmt, pCol)^, Blob[0], Length(Blob));
        Result:= 'x''' + THash.DigestAsString(Blob) + '''';
      end;
  else
    Result:= '\N';
  end;
end;

function TGoldenDb.Rows(const pSql, pRoot: string): TArray<string>;  // dl:ok opaque-to-analysis@aeb4 -- REVIEWED 2026-12-24 SELFLZ26: the calls go through sqlite3.dll entry points bound at run time
begin
  var Stmt: Pointer;
  if FPrepare(FDb, PAnsiChar(UTF8String(pSql)), -1, Stmt, nil) <> 0 then
    Fail('prepare', pSql);
  var List: TList<string>:= TList<string>.Create;
  try
    var Cells: TArray<string>;
    SetLength(Cells, FColCount(Stmt));
    var Rc: Integer:= FStep(Stmt);
    while Rc = SQLITE_ROW do
    begin
      for var C: Integer:= 0 to High(Cells) do
        Cells[C]:= Cell(Stmt, C, pRoot);
      List.Add(string.Join(#9, Cells));
      Rc:= FStep(Stmt);
    end;
    if Rc <> SQLITE_DONE then
      Fail('step', pSql);
    Result:= List.ToArray;
  finally
    List.Free;
    FFinalize(Stmt);
  end;
end;

{ dump plan }

function EntityKey(const pTable: string): string;
begin
  Result:= '';
  for var I: Integer:= Low(ENTITY_KEY) to High(ENTITY_KEY) do
    if ENTITY_KEY[I, 0] = pTable then
      Exit(ENTITY_KEY[I, 1]);
end;

{ id columns of a table: column name to the table it points at }
function ForeignKeys(pDb: TGoldenDb; const pTable: string): TDictionary<string, string>;
begin
  Result:= TDictionary<string, string>.Create;
  for var I: Integer:= Low(IMPLICIT_FK) to High(IMPLICIT_FK) do
  begin
    var Parts: TArray<string>:= IMPLICIT_FK[I, 0].Split(['.']);
    if Parts[0] = pTable then
      Result.AddOrSetValue(Parts[1], IMPLICIT_FK[I, 1]);
  end;
  for var Row: string in pDb.Rows('SELECT "from", "table" FROM pragma_foreign_key_list(''' + pTable + ''')') do  // dl:ok sql-injection-concat@e7d8 -- REVIEWED 2026-12-23 PS26-13: test harness: the table name comes from sqlite_master of the store under test and TGoldenDb.Rows binds no parameters
  begin
    var Parts: TArray<string>:= Row.Split([#9]);
    Result.AddOrSetValue(Parts[0], Parts[1]);
  end;
end;

{ the SELECT expression of one id column: the content key of the row it points at }
function RemapSql(const pColumn, pTarget: string): string;
begin
  Result:= Format('CASE WHEN %0:s IS NULL THEN NULL ELSE coalesce((SELECT %1:s FROM "%2:s" x WHERE x.id = %0:s), CASE WHEN %0:s <= 0 THEN %0:s ELSE ''%3:s'' END) END',
    [pColumn, EntityKey(pTarget), pTarget, DANGLING]);
end;

function TableItem(pDb: TGoldenDb; const pTable, pVersionKeys: string): TDumpItem;
begin
  Result:= Default(TDumpItem);
  var Select: TArray<string>:= nil;
  var Header: TArray<string>:= nil;
  var KeyColumns: string:= pDb.Rows('SELECT count(*) FROM pragma_table_info(''' + pTable + ''') WHERE pk <> 0')[0];  // dl:ok sql-injection-concat@c935 -- REVIEWED 2026-12-23 PS26-13: test harness: the table name comes from sqlite_master of the store under test and TGoldenDb.Rows binds no parameters
  var Fks: TDictionary<string, string>:= ForeignKeys(pDb, pTable);
  try
    for var Row: string in pDb.Rows('SELECT name, pk FROM pragma_table_info(''' + pTable + ''') ORDER BY cid') do  // dl:ok sql-injection-concat@3c71 -- REVIEWED 2026-12-23 PS26-13: test harness: the table name comes from sqlite_master of the store under test and TGoldenDb.Rows binds no parameters
    begin
      var Name: string:= Row.Split([#9])[0];
      var IsPk: Boolean:= Row.Split([#9])[1] <> '0';
      var Target: string;
      if not Fks.TryGetValue(Name, Target) then
        Target:= '';
      var OwnId: Boolean:= IsPk and (KeyColumns = '1') and SameText(Name, 'id') and (Target = ''); { the table's surrogate id }
      if OwnId or Name.EndsWith('_at') or Name.EndsWith('_at_unix') or Name.EndsWith('_at_fingerprint') then
        Continue;
      if SameText(pTable + '.' + Name, 'schema_meta.value') then
        Select:= Select + ['CASE WHEN t.key IN (' + pVersionKeys + ') THEN ''<version>'' ELSE t.value END']
      else if EntityKey(Target) <> '' then
        Select:= Select + [RemapSql('t."' + Name + '"', Target)]
      else
        Select:= Select + ['t."' + Name + '"'];
      Header:= Header + [Name + (if EntityKey(Target) <> '' then '->' + Target else '')];
    end;
  finally
    Fks.Free;
  end;
  if not Assigned(Select) then
    Select:= ['''<no column>'''];
  Result.Sql:= 'SELECT ' + string.Join(', ', Select) + ' FROM "' + pTable + '" t';
  Result.Header:= string.Join(#9, Header);
end;

function IsShadowOf(const pTable: string; const pFts: TArray<string>): Boolean;
begin
  Result:= False;
  for var F: string in pFts do
    if pTable.StartsWith(F + '_') and MatchText(pTable.Substring(Length(F) + 1), ['data', 'idx', 'docsize', 'config', 'content']) then
      Exit(True);
end;

function DumpPlan(pDb: TGoldenDb; const pVersionKeys: string): TDumpPlan;
const
  CIsFts = 'instr(replace(lower(coalesce(sql, '''')), '' '', ''''), ''usingfts5('') > 0';
begin
  Result:= TDumpPlan.Create;
  var Item: TDumpItem;
  var Fts: TArray<string>:= pDb.Rows('SELECT name FROM sqlite_master WHERE type = ''table'' AND ' + CIsFts);  // dl:ok sql-injection-concat@bef0 -- REVIEWED 2026-12-23 PS26-13: test harness: the concatenated text is a constant of this routine
  for var F: string in Fts do
  begin
    Item.Prep:= 'CREATE VIRTUAL TABLE temp.golden_vocab USING fts5vocab(main, ''' + F + ''', ''col'');';
    Item.Sql:= 'SELECT term, col, doc, cnt FROM temp.golden_vocab';
    Item.Header:= 'term'#9'col'#9'doc'#9'cnt';
    Result.Add(F + '~vocab', Item);
  end;
  for var T: string in pDb.Rows('SELECT name FROM sqlite_master WHERE type = ''table'' AND NOT (' + CIsFts + ')') do  // dl:ok sql-injection-concat@07d3 -- REVIEWED 2026-12-23 PS26-13: test harness: the concatenated text is a constant of this routine
    if not IsShadowOf(T, Fts) then
      Result.Add(T, TableItem(pDb, T, pVersionKeys));
  Item.Prep:= '';
  Item.Sql:= 'SELECT type, name, tbl_name, coalesce(sql, '''') FROM sqlite_master WHERE name NOT LIKE ''sqlite_autoindex%''';
  Item.Header:= 'type'#9'name'#9'tbl_name'#9'sql';
  Result.Add('~schema', Item);
end;

{ sorted rows of one item; pHeader receives its column set }
function Dump(const pDll, pFile, pName: string; pPlan: TDumpPlan; const pRoot: string; out pHeader: string): TArray<string>;
begin
  Result:= nil;
  var Item: TDumpItem;
  pHeader:= MISSING_TABLE;
  if not pPlan.TryGetValue(pName, Item) then
    Exit;
  pHeader:= Item.Header;
  var Db: TGoldenDb:= TGoldenDb.Create(pDll, pFile, OPEN_READONLY); { one connection per item: temp.golden_vocab is made anew }
  try
    if Item.Prep <> '' then
      Db.Exec(Item.Prep);
    Result:= Db.Rows(Item.Sql, pRoot);
  finally
    Db.Free;
  end;
  if SameText(pName, 'schema_meta') then
  begin
    var UnixTime: TRegEx:= TRegEx.Create('\b1[6-9]\d{8}\b');
    for var I: Integer:= 0 to High(Result) do
      Result[I]:= UnixTime.Replace(Result[I], '<unix>');
  end;
  TArray.Sort<string>(Result, TStringComparer.Ordinal);
end;

{ multiset difference of two sorted row lists }
procedure DiffRows(const pA, pB: TArray<string>; pOnlyA, pOnlyB: TList<string>);
begin
  var A: Integer:= 0;
  var B: Integer:= 0;
  while (A < Length(pA)) and (B < Length(pB)) do
  begin
    var Order: Integer:= CompareStr(pA[A], pB[B]);
    if Order < 0 then
      pOnlyA.Add(pA[A])
    else if Order > 0 then
      pOnlyB.Add(pB[B]);
    if Order <= 0 then
      Inc(A);
    if Order >= 0 then
      Inc(B);
  end;
  for var I: Integer:= A to High(pA) do
    pOnlyA.Add(pA[I]);
  for var I: Integer:= B to High(pB) do
    pOnlyB.Add(pB[I]);
end;

function FirstLines(pList: TList<string>; pMax: Integer; const pMark: string): string;
begin
  var Lines: TArray<string>;
  SetLength(Lines, Min(pList.Count, pMax));
  for var I: Integer:= 0 to High(Lines) do
    Lines[I]:= pMark + pList[I] + sLineBreak;
  Result:= string.Join('', Lines);
end;

{ TGoldenResult }

function TGoldenResult.Identical: Boolean;
begin
  Result:= not Assigned(Differ);
end;

function TGoldenResult.Show: string;
begin
  Result:= (if Identical then Format('IDENTICAL (%d tables, %d rows)', [Tables, RowsA])
    else Format('DIFFERENT (%d table(s): %s)', [Length(Differ), string.Join(', ', Differ)])) + sLineBreak + Detail;
end;

{ TGoldenMutation }

class function TGoldenMutation.BySql(const pSql: string): TGoldenMutation;
begin
  Result.Sql:= pSql;
  Result.Renumber:= False;
end;

class function TGoldenMutation.Renumbered: TGoldenMutation;
begin
  Result.Sql:= '';
  Result.Renumber:= True;
end;

{ TGoldenHarness }

{ relative paths of all files below a folder, ordinal order }
function RelFiles(const pDir: string): TArray<string>;
begin
  Result:= TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories);
  for var I: Integer:= 0 to High(Result) do
    Result[I]:= Result[I].Substring(Length(pDir) + 1);
  TArray.Sort<string>(Result, TStringComparer.Ordinal);
end;

{ stamps every corpus file with the commit time and writes the manifest; its SHA-256 }
function TGoldenHarness.Seal: string;
begin
  var Stamp: TDateTime:= ISO8601ToDate('2026-12-04T16:36:22Z'); { commit time of 4f1aa886e }
  for var F: string in RelFiles(FCorpusSrc) do
    TFile.SetLastWriteTimeUtc(FCorpusSrc + '\' + F, Stamp);
  WriteManifest;
  Result:= THashSHA2.GetHashStringFromFile(FCorpusSrc + '\' + MANIFEST).ToLower;
end;

procedure TGoldenHarness.WriteManifest;
begin
  var Lines: TArray<string>:= RelFiles(FCorpusSrc);
  for var I: Integer:= 0 to High(Lines) do
    Lines[I]:= THashSHA2.GetHashStringFromFile(FCorpusSrc + '\' + Lines[I]).ToLower + ' ' + Lines[I].Replace('\', '/');
  TArray.Sort<string>(Lines, TStringComparer.Ordinal);
  TFile.WriteAllText(FCorpusSrc + '\' + MANIFEST, string.Join(#13#10, Lines) + #13#10, TEncoding.ASCII);
end;

procedure TGoldenHarness.RestoreCorpus;
begin
  if TDirectory.Exists(FWork + '\corpus') then
    TDirectory.Delete(FWork + '\corpus', True);
  TDirectory.Copy(FCorpusSrc, FWork + '\corpus');
end;

procedure CheckIndexed(pProc: TDLAsyncProcess; const pDb: string);
begin
  var Ended: Boolean:= pProc.WaitOrKill(INDEX_TIMEOUT_MS);
  var Code: Integer:= pProc.ExitCode;
  if not Ended or (Code <> 0) or not TFile.Exists(pDb) then
    raise EGoldenStore.CreateFmt('index %s failed: exit %d%s%s', [pDb, Code, sLineBreak, pProc.Outcome.Both]);
end;

{ A and B index the same corpus path side by side, each into its own store; cwd = the working folder, so no repo configuration is picked up }
procedure TGoldenHarness.IndexPair(const pDbA, pDbB: string);
begin
  var ArgsA: TArray<string>:= ['index', FWork + '\corpus', '--db', pDbA];
  var ArgsB: TArray<string>:= ['index', FWork + '\corpus', '--db', pDbB];
  if FDepth <> '' then
  begin
    ArgsA:= ArgsA + [FDepth];
    ArgsB:= ArgsB + [FDepth];
  end;
  var RunA: TDLAsyncProcess:= TDLAsyncProcess.Create(FExeA, ArgsA, FWork);
  try
    var RunB: TDLAsyncProcess:= TDLAsyncProcess.Create(FExeB, ArgsB, FWork);
    try
      CheckIndexed(RunA, pDbA);
      CheckIndexed(RunB, pDbB);
    finally
      RunB.Free;
    end;
  finally
    RunA.Free;
  end;
end;

constructor TGoldenHarness.Create(const pWork, pExeA, pExeB: string);
begin
  inherited Create;
  FWork:= pWork;
  FCorpusSrc:= pWork + '\corpus-src';
  FRoot:= pWork + '\corpus';
  FExeA:= pExeA;
  FExeB:= pExeB;
  FDll:= TPath.Combine(TPath.GetDirectoryName(pExeA), 'sqlite3.dll');
end;

function TGoldenHarness.UnpackCorpus(const pZip: string): string;
begin
  TZipFile.ExtractZipFile(pZip, FCorpusSrc);
  Result:= Seal;
end;

function TGoldenHarness.UnpackFullCorpus(const pRepo: string): string;
begin
  var Zip: string:= FWork + '\corpus-full.zip';
  var Git: TDLProcResult:= TDLProcess.Run('git.exe', ['-C', pRepo, 'archive', '--format=zip', '-o', Zip, CORPUS_COMMIT, '--', 'src', 'tests/callresolve',
    'tests/lint-project', 'tests/fixtures/fieldrepo', 'tests/fixtures/v156', 'tests/fixtures/formsmap-v6'], FWork);
  if Git.ExitCode <> 0 then
    raise EGoldenStore.Create('git archive ' + CORPUS_COMMIT + ' failed: ' + Git.Both);
  TZipFile.ExtractZipFile(Zip, FCorpusSrc);
  for var F: string in RelFiles(FCorpusSrc) do
    if not MatchText(TPath.GetExtension(F), ['.pas', '.dfm', '.dpr', '.dpk', '.inc']) then
      TFile.Delete(FCorpusSrc + '\' + F);
  Result:= Seal;
end;

procedure TGoldenHarness.CopyCorpus(const pDir: string);
begin
  TDirectory.Copy(pDir, FCorpusSrc);
end;

procedure CopyStore(const pFrom, pTo: string);
begin
  for var Suffix: string in ['', '-wal', '-shm'] do
    if TFile.Exists(pFrom + Suffix) then
      TFile.Copy(pFrom + Suffix, pTo + Suffix);
end;

function TGoldenHarness.Fresh: TGoldenResult;
begin
  RestoreCorpus;
  TDirectory.CreateDirectory(FWork + '\fresh');
  IndexPair(Store(GOLDEN_FRESH_A), Store('fresh\b'));
  Result:= Compare(Store(GOLDEN_FRESH_A), Store('fresh\b'), 'fresh', Default(TGoldenMutation));
end;

{ the edit set: files picked by their position in the ordinal list, so one corpus always gets the same edits }
function PlanEdits(const pDir: string): TArray<TEdit>;
const
  CMinStride = 25;
  CStrides = 30;
  CDfmStrides = 10;
  CMinDfmStride = 3;

  function OfExt(const pExt: string): TArray<string>;
  begin
    Result:= nil;
    for var F: string in RelFiles(pDir) do
      if SameText(TPath.GetExtension(F), pExt) then
        Result:= Result + [F];
  end;

  function NewEdit(pKind: TEditKind; const pPath: string; pIndex: Integer): TEdit;
  begin
    Result.Kind:= pKind;
    Result.Path:= pPath;
    Result.Index:= pIndex;
  end;

begin
  Result:= nil;
  var Pas: TArray<string>:= OfExt('.pas');
  var Biggest: string:= '';
  var BiggestSize: Int64:= -1;
  for var F: string in Pas do
    if TFile.GetSize(pDir + '\' + F) > BiggestSize then
    begin
      Biggest:= F;
      BiggestSize:= TFile.GetSize(pDir + '\' + F);
    end;
  var Stride: Integer:= Max(CMinStride, Length(Pas) div CStrides);
  for var I: Integer:= 0 to High(Pas) do
  begin
    var Slot: Integer:= I mod Stride;
    if Odd(Slot) and (Slot div 2 <= Ord(ekDelete)) and not SameStr(Pas[I], Biggest) then
      Result:= Result + [NewEdit(TEditKind(Slot div 2), Pas[I], I)];
  end;
  Result:= Result + [NewEdit(ekShift, Biggest, -1)];
  var Dfm: TArray<string>:= OfExt('.dfm');
  Stride:= Max(CMinDfmStride, Length(Dfm) div CDfmStrides);
  for var I: Integer:= 0 to High(Dfm) do
    if I mod Stride = 1 then
      Result:= Result + [NewEdit(ekForm, Dfm[I], I)];
end;

{ inserts a self-recursive routine before the first routine of the implementation section; False when there is none }
function AddRoutine(var pText: string; pIndex: Integer): Boolean;
begin
  var Impl: TMatch:= TRegEx.Match(pText, '(?im)^\s*implementation\b');
  if not Impl.Success then
    Exit(False);
  var At: TMatch:= TRegEx.Create('(?im)^(procedure|function)\s').Match(pText, Impl.Index + Impl.Length);
  Result:= At.Success;
  if Result then
    Insert(Format('procedure GoldenEditAdded%0:d;'#13#10'begin'#13#10'  GoldenEditAdded%0:d;'#13#10'end;'#13#10#13#10, [pIndex]), pText, At.Index);
end;

{ changes the first Caption, else the first Left, of a form; the kind of edit done }
function EditForm(var pText: string): string;
begin
  var Hit: TMatch:= TRegEx.Match(pText, '(?m)^\s*Caption = ''');
  if Hit.Success then
  begin
    Insert('G', pText, Hit.Index + Hit.Length);
    Exit('dfm');
  end;
  Hit:= TRegEx.Match(pText, '(?m)^(\s*Left = )(\d+)');
  if not Hit.Success then
    Exit('dfm-skipped');
  var Digits: TGroup:= Hit.Groups[2];
  Delete(pText, Digits.Index, Digits.Length);
  Insert(IntToStr(StrToInt(Digits.Value) + 1), pText, Digits.Index);
  Result:= 'dfm-left';
end;

{ deletes a unit and its form; the kind of edit done }
function DeleteUnit(const pFile: string): string;
begin
  TFile.Delete(pFile);
  var Form: string:= TPath.ChangeExtension(pFile, '.dfm');
  if not TFile.Exists(Form) then
    Exit('delete');
  TFile.Delete(Form);
  Result:= 'delete+dfm';
end;

{ the text after one content edit; pDone receives the kind really done }
function EditText(const pText: string; const pEdit: TEdit; out pDone: string): string;
const
  CAppend = #13#10'// golden-edit append'#13#10;
begin
  Result:= pText;
  pDone:= 'append';
  case pEdit.Kind of
    ekShift:
      begin
        pDone:= 'shift';
        Result:= '// golden-edit shift'#13#10 + pText;
      end;
    ekForm: pDone:= EditForm(Result);
    ekAddRoutine:
      begin
        var Added: Boolean:= AddRoutine(Result, pEdit.Index);
        pDone:= (if Added then 'addproc' else 'addproc-as-append');
        if not Added then
          Result:= pText + CAppend;
      end;
  else
    Result:= pText + CAppend;
  end;
end;

{ applies one edit; returns the kind really done, '' when an earlier edit deleted the file }
function ApplyEdit(const pDir: string; const pEdit: TEdit; pBytes: TEncoding): string;
begin
  var F: string:= pDir + '\' + pEdit.Path;
  if not TFile.Exists(F) then
    Exit('');
  case pEdit.Kind of
    ekTouch:
      begin
        TFile.SetLastWriteTimeUtc(F, IncHour(TFile.GetLastWriteTimeUtc(F)));
        Result:= 'touch';
      end;
    ekDelete: Result:= DeleteUnit(F);
  else
    TFile.WriteAllBytes(F, pBytes.GetBytes(EditText(pBytes.GetString(TFile.ReadAllBytes(F)), pEdit, Result)));
  end;
end;

{ applies the edit set and adds one new unit; "kind count" pairs, the list goes to edits.txt }
function ApplyEdits(const pWork: string): string;
begin
  var Log: TStringList:= TStringList.Create;
  var Counts: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var Bytes: TEncoding:= TEncoding.GetEncoding(LATIN1);
  try
    for var E: TEdit in PlanEdits(pWork + '\corpus') do
    begin
      var Done: string:= ApplyEdit(pWork + '\corpus', E, Bytes);
      if Done = '' then
        Continue;
      var N: Integer;
      if not Counts.TryGetValue(Done, N) then
        N:= 0;
      Counts.AddOrSetValue(Done, N + 1);
      Log.Add(Done + #9 + E.Path);
    end;
    TDirectory.CreateDirectory(pWork + '\corpus\golden_added');
    TFile.WriteAllText(pWork + '\corpus\golden_added\GoldenAdded.pas', ADDED_UNIT, TEncoding.ASCII);
    Counts.Add('add', 1);
    Log.Add('add'#9'golden_added\GoldenAdded.pas');
    Log.SaveToFile(pWork + '\edits.txt', TEncoding.ASCII);
    var Kinds: TArray<string>:= Counts.Keys.ToArray;
    TArray.Sort<string>(Kinds);
    for var I: Integer:= 0 to High(Kinds) do
      Kinds[I]:= Kinds[I] + ' ' + IntToStr(Counts[Kinds[I]]);
    Result:= string.Join(', ', Kinds);
  finally
    Bytes.Free;
    Counts.Free;
    Log.Free;
  end;
end;

function TGoldenHarness.InPlace: TGoldenResult;  // dl:ok separate-query-from-modifier@5c9c -- REVIEWED 2026-12-23 PS26-13: the verdict and the list of edits that led to it come from one run; Edits only reports the last run
begin
  RestoreCorpus;
  TDirectory.CreateDirectory(FWork + '\inplace');
  for var Name: string in ['base', 'a', 'b'] do
    CopyStore(Store(GOLDEN_FRESH_A), Store('inplace\' + Name)); { the fresh A store is the index of the pristine corpus }
  FEdits:= ApplyEdits(FWork);
  Sleep(SETTLE_MS); { a file read inside the second of its last write is stored unsettled (files.size = -(size + 1)); A and B may fall on either side of it }
  IndexPair(Store(GOLDEN_INPLACE_A), Store('inplace\b'));
  Result:= Compare(Store(GOLDEN_INPLACE_A), Store('inplace\b'), 'inplace', Default(TGoldenMutation));
end;

function OffsetOf(const pTable: string): string;
begin
  Result:= '';
  for var I: Integer:= Low(RENUMBER_OFFSET) to High(RENUMBER_OFFSET) do
    if RENUMBER_OFFSET[I, 0] = pTable then
      Exit(RENUMBER_OFFSET[I, 1]);
end;

{ shifts every files / symbols / refs id and every reference to it; the number of rows changed }
function Renumber(pDb: TGoldenDb): Integer;
begin
  var Script: TStringBuilder:= TStringBuilder.Create('BEGIN;');
  try
    for var T: string in pDb.Rows('SELECT name FROM sqlite_master WHERE type = ''table'' AND upper(coalesce(sql, '''')) NOT LIKE ''CREATE VIRTUAL%''') do
    begin
      var Fks: TDictionary<string, string>:= ForeignKeys(pDb, T);
      try
        for var Fk: TPair<string, string> in Fks do
          if OffsetOf(Fk.Value) <> '' then
            Script.AppendFormat('UPDATE "%0:s" SET "%1:s" = "%1:s" + %2:s WHERE "%1:s" > 0;', [T, Fk.Key, OffsetOf(Fk.Value)]);
      finally
        Fks.Free;
      end;
    end;
    for var I: Integer:= Low(RENUMBER_OFFSET) to High(RENUMBER_OFFSET) do
      Script.AppendFormat('UPDATE "%s" SET id = id + %s;', [RENUMBER_OFFSET[I, 0], RENUMBER_OFFSET[I, 1]]);
    Result:= pDb.Exec(Script.ToString + 'COMMIT;');
  finally
    Script.Free;
  end;
end;

function PlanOf(const pDll, pFile, pVersionKeys: string): TDumpPlan;
begin
  var Db: TGoldenDb:= TGoldenDb.Create(pDll, pFile, OPEN_READONLY);
  try
    Result:= DumpPlan(Db, pVersionKeys);
  finally
    Db.Free;
  end;
end;

{ item names of both plans, ordinal order }
function UnionNames(pA, pB: TDumpPlan): TArray<string>;
begin
  Result:= pA.Keys.ToArray;
  for var Name: string in pB.Keys do
    if not pA.ContainsKey(Name) then
      Result:= Result + [Name];
  TArray.Sort<string>(Result, TStringComparer.Ordinal);
end;

{ copies store B, applies the mutation to the copy; the number of rows changed }
function MutateCopy(const pDll, pFrom, pCopy: string; const pMutation: TGoldenMutation): Integer;
begin
  CopyStore(pFrom, pCopy);
  var Db: TGoldenDb:= TGoldenDb.Create(pDll, pCopy, OPEN_READWRITE);
  try
    Result:= (if pMutation.Renumber then Renumber(Db) else Db.Exec(pMutation.Sql));
  finally
    Db.Free;
  end;
  if Result = 0 then
    raise EGoldenStore.Create('the mutation changed no row: ' + pMutation.Sql);
end;

{ '' when one item is equal on both sides, else its report; the full diff goes to pDiffFile }
function ItemReport(const pName: string; const pA, pB: TArray<string>; const pHeaderA, pHeaderB, pDiffFile: string): string;
begin
  Result:= '';
  var OnlyA: TList<string>:= TList<string>.Create;
  var OnlyB: TList<string>:= TList<string>.Create;
  try
    DiffRows(pA, pB, OnlyA, OnlyB);
    if SameStr(pHeaderA, pHeaderB) and (OnlyA.Count = 0) and (OnlyB.Count = 0) then
      Exit;
    var Head: string:= Format('%s: rows A %d, rows B %d, only A %d, only B %d', [pName, Length(pA), Length(pB), OnlyA.Count, OnlyB.Count]) + sLineBreak;
    if not SameStr(pHeaderA, pHeaderB) then
      Head:= Head + 'header A: ' + pHeaderA + sLineBreak + 'header B: ' + pHeaderB + sLineBreak;
    TFile.WriteAllText(pDiffFile, Head + FirstLines(OnlyA, DIFF_LINES, '- ') + FirstLines(OnlyB, DIFF_LINES, '+ '), TEncoding.UTF8);
    Result:= Head + FirstLines(OnlyA, DETAIL_LINES, '- ') + FirstLines(OnlyB, DETAIL_LINES, '+ ');
  finally
    OnlyB.Free;
    OnlyA.Free;
  end;
end;

function TGoldenHarness.Compare(const pDbA, pDbB, pTag: string; const pMutation: TGoldenMutation): TGoldenResult;
begin
  Result:= Default(TGoldenResult);
  var OutDir: string:= FWork + '\' + pTag;
  TDirectory.CreateDirectory(OutDir);
  var DbB: string:= pDbB;
  if pMutation.Renumber or (pMutation.Sql <> '') then
  begin
    DbB:= OutDir + '\b-mutated.sqlite';
    Result.Changed:= MutateCopy(FDll, pDbB, DbB, pMutation);
  end;
  var PlanA: TDumpPlan:= nil;
  var PlanB: TDumpPlan:= nil;
  try
    var MaskedKeys: string:= (if FKeepVersionStamps then '''''' else VERSION_KEYS);
    PlanA:= PlanOf(FDll, pDbA, MaskedKeys);
    PlanB:= PlanOf(FDll, DbB, MaskedKeys);
    var Names: TArray<string>:= UnionNames(PlanA, PlanB);
    Result.Tables:= Length(Names);
    for var Name: string in Names do
    begin
      var HeaderA: string;
      var HeaderB: string;
      var RowsA: TArray<string>:= Dump(FDll, pDbA, Name, PlanA, FRoot, HeaderA);
      var RowsB: TArray<string>:= Dump(FDll, DbB, Name, PlanB, FRoot, HeaderB);
      Inc(Result.RowsA, Length(RowsA));
      Inc(Result.RowsB, Length(RowsB));
      var Report: string:= ItemReport(Name, RowsA, RowsB, HeaderA, HeaderB, OutDir + '\' + Name + '.diff');
      if Report = '' then
        Continue;
      Result.Differ:= Result.Differ + [Name];
      Result.Detail:= Result.Detail + Report;
    end;
  finally
    PlanB.Free;
    PlanA.Free;
  end;
  TFile.WriteAllText(OutDir + '\result.txt', Result.Show, TEncoding.UTF8);
end;

function TGoldenHarness.Scalar(const pDb, pSql: string): string;
begin
  var Db: TGoldenDb:= TGoldenDb.Create(FDll, pDb, OPEN_READONLY);
  try
    var Found: TArray<string>:= Db.Rows(pSql);
    Result:= (if Assigned(Found) then Found[0].Split([#9])[0] else '');
  finally
    Db.Free;
  end;
end;

function TGoldenHarness.Store(const pName: string): string;
begin
  Result:= FWork + '\' + pName + '.sqlite';
end;

end.
