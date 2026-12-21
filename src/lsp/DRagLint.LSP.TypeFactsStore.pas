unit DRagLint.LSP.TypeFactsStore;

{ 2.2 LSPS01 (slice S1, spec section 4): the typefacts SIDECAR, a SQLite file beside the index
  (`<project folder>\_D-RAG\<base>.typefacts.sqlite`). The index is never opened for writing here: a DelphiLSP run takes
  minutes and must not hold the lock the indexer and the IDE plugin need. No index schema change, no extractor bump.
  2.2 LSPS7P (S7): the index's last stage, lsp-edges (DRagLint.Index.LspEdges), reads it to bind the sites the DL
  resolver left unbound; the DL resolve pass itself still never reads it. }

interface

uses
    System.SysUtils
  , FireDAC.Comp.Client
  , DRagLint.LSP.TypeFacts
  ;

const
  /// <summary>Schema version of the sidecar (table meta, key schema).</summary>
  TYPEFACTS_SCHEMA = 1;

type
  /// <summary>Raised when the sidecar file has another schema version.</summary>
  ETypeFactsStore = class(Exception);

  /// <summary>Reads and writes the type_facts table of one sidecar file.</summary>
  /// <remarks>Not thread-safe; one instance per run. The file is created with its schema on first open.</remarks>
  TTypeFactsStore = class
  strict private
    FConn: TFDConnection;
    FFind: TFDQuery;
    FPut : TFDQuery;
    procedure CreateSchema;
    class procedure ReadRow(const pQ: TFDQuery; out pFact: TTypeFact); static;
  public
    /// <summary>Opens (creates when absent) the sidecar.</summary>
    /// <param name="pPath">The .typefacts.sqlite file; its folder must exist.</param>
    /// <exception cref="ETypeFactsStore">The file is a sidecar of another schema version.</exception>
    constructor Create(const pPath: string);
    /// <summary>Closes the file.</summary>
    destructor Destroy; override;
    /// <summary>The stored fact of one site.</summary>
    /// <param name="pPath">Site file (compared case-insensitively).</param>
    /// <param name="pLine">1-based line.</param>
    /// <param name="pCol">1-based column.</param>
    /// <param name="pFact">The fact when found.</param>
    /// <returns>True when a row exists, valid or stale.</returns>
    function Find(const pPath: string; pLine, pCol: Integer; out pFact: TTypeFact): Boolean;
    /// <summary>2.2 LSPS7P: every fact that can bind a call -- outcome answered, with a declaration path and line --
    /// in key order (file, line, col). Freshness is the caller's check (spec 3.3).</summary>
    /// <returns>The facts; empty when there are none.</returns>
    function AnsweredWithDecl: TArray<TTypeFact>;
    /// <summary>Every stored fact of one site file (2.2 LSPS4: a rule reads a whole file's facts once).</summary>
    /// <param name="pPath">Site file (compared case-insensitively).</param>
    /// <returns>The rows, valid or stale, in line / column order; empty when none.</returns>
    function FactsOfFile(const pPath: string): TArray<TTypeFact>;
    /// <summary>Writes (replaces) the fact of its site.</summary>
    /// <param name="pFact">The fact; FilePath, Line and Col are the key.</param>
    procedure Put(const pFact: TTypeFact);
    /// <summary>Deletes every fact (--rebuild).</summary>
    procedure Clear;
    /// <summary>Number of stored facts.</summary>
    /// <returns>Row count of type_facts.</returns>
    function Count: Integer;
    /// <summary>A meta value (the typefacts run records config_path and lsp_exe so a later lint can tell a fact is stale).</summary>
    /// <param name="pKey">The key.</param>
    /// <returns>The value; '' when the key is absent.</returns>
    function GetMeta(const pKey: string): string;
    /// <summary>Writes (replaces) a meta value.</summary>
    /// <param name="pKey">The key; not 'schema'.</param>
    /// <param name="pValue">The value.</param>
    procedure SetMeta(const pKey, pValue: string);
    /// <summary>Starts a write batch.</summary>
    procedure BeginBatch;
    /// <summary>Commits the write batch.</summary>
    procedure EndBatch;
  end;

/// <summary>The sidecar path of an index DB: the same folder and base name, extension .typefacts.sqlite.</summary>
/// <param name="pIndexDb">The index DB, e.g. C:\P\_D-RAG\App.sqlite.</param>
/// <returns>C:\P\_D-RAG\App.typefacts.sqlite.</returns>
function TypeFactsPathFor(const pIndexDb: string): string;

implementation

uses
    System.Variants
  , FireDAC.Stan.Def
  , FireDAC.Stan.Async
  , FireDAC.Stan.Param
  , FireDAC.Phys
  , FireDAC.Phys.SQLite
  , FireDAC.DApt
  ;

const
  COLS = 'file_path, file_hash, line, col, name, signature, decl_kind, lsp_type_text, owner_qname, member_name, ' +
    'decl_path, decl_line, decl_hash, settings_hash, lsp_version, outcome, detail, asked_at';

function TypeFactsPathFor(const pIndexDb: string): string;
begin
  Result:= ChangeFileExt(pIndexDb, '.typefacts.sqlite');
end;

constructor TTypeFactsStore.Create(const pPath: string);
begin
  inherited Create;
  FConn:= TFDConnection.Create(nil);
  FConn.LoginPrompt:= False;
  FConn.Params.Values['DriverID']:= 'SQLite';
  FConn.Params.Values['Database']:= pPath;
  FConn.Params.Values['OpenMode']:= 'CreateUTF8';
  FConn.Params.Values['LockingMode']:= 'Normal';
  FConn.Params.Values['StringFormat']:= 'Unicode';
  FConn.Connected:= True;
  CreateSchema;
  FFind:= TFDQuery.Create(nil);
  FFind.Connection:= FConn;
  FFind.SQL.Text:= 'SELECT ' + COLS + ' FROM type_facts WHERE file_path = :p COLLATE NOCASE AND line = :l AND col = :c';
  FPut:= TFDQuery.Create(nil);
  FPut.Connection:= FConn;
  FPut.SQL.Text:= 'INSERT OR REPLACE INTO type_facts (' + COLS + ') VALUES (:file_path, :file_hash, :line, :col, :name, ' +
    ':signature, :decl_kind, :lsp_type_text, :owner_qname, :member_name, :decl_path, :decl_line, :decl_hash, ' +
    ':settings_hash, :lsp_version, :outcome, :detail, :asked_at)';
end;

destructor TTypeFactsStore.Destroy;
begin
  FPut.Free;
  FFind.Free;
  FConn.Free;
  inherited;
end;

procedure TTypeFactsStore.CreateSchema;
var
  Ver: Variant;
begin
  FConn.ExecSQL('CREATE TABLE IF NOT EXISTS meta (key TEXT PRIMARY KEY, value TEXT)');
  FConn.ExecSQL('CREATE TABLE IF NOT EXISTS type_facts (file_path TEXT NOT NULL COLLATE NOCASE, file_hash TEXT NOT NULL, ' +
    'line INTEGER NOT NULL, col INTEGER NOT NULL, name TEXT, signature TEXT, decl_kind TEXT, lsp_type_text TEXT, ' +
    'owner_qname TEXT, member_name TEXT, decl_path TEXT, decl_line INTEGER, decl_hash TEXT, settings_hash TEXT, ' +
    'lsp_version TEXT, outcome TEXT NOT NULL, detail TEXT, asked_at TEXT, PRIMARY KEY (file_path, line, col))');
  Ver:= FConn.ExecSQLScalar('SELECT value FROM meta WHERE key = ''schema''');
  if VarIsNull(Ver) or VarIsEmpty(Ver) then
    FConn.ExecSQL('INSERT INTO meta (key, value) VALUES (''schema'', ''' + IntToStr(TYPEFACTS_SCHEMA) + ''')')
  else if StrToIntDef(VarToStr(Ver), 0) <> TYPEFACTS_SCHEMA then
    raise ETypeFactsStore.CreateFmt('typefacts sidecar schema %s, this engine writes %d: delete the file or run with --rebuild',
      [VarToStr(Ver), TYPEFACTS_SCHEMA]);
end;

function TTypeFactsStore.Find(const pPath: string; pLine, pCol: Integer; out pFact: TTypeFact): Boolean;
begin
  pFact:= Default(TTypeFact);
  FFind.ParamByName('p').AsString:= pPath;
  FFind.ParamByName('l').AsInteger:= pLine;
  FFind.ParamByName('c').AsInteger:= pCol;
  FFind.Open;
  try
    Result:= not FFind.Eof;
    if Result then ReadRow(FFind, pFact);
  finally
    FFind.Close;
  end;
end;

class procedure TTypeFactsStore.ReadRow(const pQ: TFDQuery; out pFact: TTypeFact);
begin
  pFact:= Default(TTypeFact);
  pFact.FilePath    := pQ.FieldByName('file_path').AsString;
  pFact.FileHash    := pQ.FieldByName('file_hash').AsString;
  pFact.Line        := pQ.FieldByName('line').AsInteger;
  pFact.Col         := pQ.FieldByName('col').AsInteger;
  pFact.Name        := pQ.FieldByName('name').AsString;
  pFact.Signature   := pQ.FieldByName('signature').AsString;
  pFact.DeclKind    := pQ.FieldByName('decl_kind').AsString;
  pFact.LspTypeText := pQ.FieldByName('lsp_type_text').AsString;
  pFact.OwnerQName  := pQ.FieldByName('owner_qname').AsString;
  pFact.MemberName  := pQ.FieldByName('member_name').AsString;
  pFact.DeclPath    := pQ.FieldByName('decl_path').AsString;
  pFact.DeclLine    := pQ.FieldByName('decl_line').AsInteger;
  pFact.DeclHash    := pQ.FieldByName('decl_hash').AsString;
  pFact.SettingsHash:= pQ.FieldByName('settings_hash').AsString;
  pFact.LspVersion  := pQ.FieldByName('lsp_version').AsString;
  pFact.Outcome     := OutcomeOf(pQ.FieldByName('outcome').AsString);
  pFact.Detail      := pQ.FieldByName('detail').AsString;
end;

function TTypeFactsStore.AnsweredWithDecl: TArray<TTypeFact>;
var
  Q: TFDQuery;
  F: TTypeFact;
begin
  Result:= nil;
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT ' + COLS + ' FROM type_facts WHERE outcome = ''answered'' AND COALESCE(decl_path, '''') <> '''' ' +
      'AND decl_line > 0 ORDER BY file_path, line, col';
    Q.Open;
    while not Q.Eof do
    begin
      ReadRow(Q, F);
      Result:= Result + [F];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TTypeFactsStore.FactsOfFile(const pPath: string): TArray<TTypeFact>;
begin
  Result:= nil;
  var Q: TFDQuery:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT file_hash, line, col, name, signature, decl_kind, lsp_type_text, owner_qname, member_name, ' +
      'decl_path, decl_line, decl_hash, settings_hash, lsp_version, outcome, detail FROM type_facts ' +
      'WHERE file_path = :p COLLATE NOCASE ORDER BY line, col';
    Q.ParamByName('p').AsString:= pPath;
    Q.Open;   { column order = the SELECT list: the loop reads by index }
    while not Q.Eof do
    begin
      var F: TTypeFact:= Default(TTypeFact);
      F.FilePath    := pPath;
      F.FileHash    := Q.Fields[0].AsString;
      F.Line        := Q.Fields[1].AsInteger;
      F.Col         := Q.Fields[2].AsInteger;
      F.Name        := Q.Fields[3].AsString;
      F.Signature   := Q.Fields[4].AsString;
      F.DeclKind    := Q.Fields[5].AsString;
      F.LspTypeText := Q.Fields[6].AsString;
      F.OwnerQName  := Q.Fields[7].AsString;
      F.MemberName  := Q.Fields[8].AsString;
      F.DeclPath    := Q.Fields[9].AsString;
      F.DeclLine    := Q.Fields[10].AsInteger;
      F.DeclHash    := Q.Fields[11].AsString;
      F.SettingsHash:= Q.Fields[12].AsString;
      F.LspVersion  := Q.Fields[13].AsString;
      F.Outcome     := OutcomeOf(Q.Fields[14].AsString);
      F.Detail      := Q.Fields[15].AsString;
      Result:= Result + [F];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TTypeFactsStore.Put(const pFact: TTypeFact);
begin
  FPut.ParamByName('file_path').AsString    := pFact.FilePath;
  FPut.ParamByName('file_hash').AsString    := pFact.FileHash;
  FPut.ParamByName('line').AsInteger        := pFact.Line;
  FPut.ParamByName('col').AsInteger         := pFact.Col;
  FPut.ParamByName('name').AsString         := pFact.Name;
  FPut.ParamByName('signature').AsString    := pFact.Signature;
  FPut.ParamByName('decl_kind').AsString    := pFact.DeclKind;
  FPut.ParamByName('lsp_type_text').AsString:= pFact.LspTypeText;
  FPut.ParamByName('owner_qname').AsString  := pFact.OwnerQName;
  FPut.ParamByName('member_name').AsString  := pFact.MemberName;
  FPut.ParamByName('decl_path').AsString    := pFact.DeclPath;
  FPut.ParamByName('decl_line').AsInteger   := pFact.DeclLine;
  FPut.ParamByName('decl_hash').AsString    := pFact.DeclHash;
  FPut.ParamByName('settings_hash').AsString:= pFact.SettingsHash;
  FPut.ParamByName('lsp_version').AsString  := pFact.LspVersion;
  FPut.ParamByName('outcome').AsString      := OutcomeName(pFact.Outcome);
  FPut.ParamByName('detail').AsString       := pFact.Detail;
  FPut.ParamByName('asked_at').AsString     := FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', Now);
  FPut.ExecSQL;
end;

procedure TTypeFactsStore.Clear;
begin
  FConn.ExecSQL('DELETE FROM type_facts');  // dl:ok sql-update-delete-without-where@9f14 -- REVIEWED 2026-12-21 LSPS01: --rebuild empties the whole sidecar on purpose
end;

function TTypeFactsStore.Count: Integer;
begin
  Result:= FConn.ExecSQLScalar('SELECT COUNT(*) FROM type_facts');
end;

function TTypeFactsStore.GetMeta(const pKey: string): string;
begin
  Result:= VarToStr(FConn.ExecSQLScalar('SELECT value FROM meta WHERE key = :k', [pKey]));
end;

procedure TTypeFactsStore.SetMeta(const pKey, pValue: string);
begin
  FConn.ExecSQL('INSERT OR REPLACE INTO meta (key, value) VALUES (:k, :v)', [pKey, pValue]);
end;

procedure TTypeFactsStore.BeginBatch;
begin
  if not FConn.InTransaction then FConn.StartTransaction;
end;

procedure TTypeFactsStore.EndBatch;
begin
  if FConn.InTransaction then FConn.Commit;
end;

end.
