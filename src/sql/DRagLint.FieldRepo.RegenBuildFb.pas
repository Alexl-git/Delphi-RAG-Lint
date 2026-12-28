unit DRagLint.FieldRepo.RegenBuildFb;

{ drag-lint 1.65 -- lane RG-B, RG-PUMP (SPEC-db-regeneration sections 4 and 5): `repo regen-build` on Firebird 4.
  Executes a reviewed plan directory into a NEW local database file: create (page size + default character set of the
  source), domains / tables / sequences, the data load (ONE read-only SNAPSHOT of the source, row batches, one prepared
  insert executed per row -- see TFbRowSink.WriteBatch -- one commit per table), keys / computed / checks / FKs / indices, sequence values, procedural objects / grants /
  comments, index statistics, then regen-verify. The source is only read; an existing target is refused; every step
  goes to <plan>\journal.txt; a failed build leaves the target marked INCOMPLETE for --discard. The rows move through
  IRegenRowSource / IRegenRowSink (errata E5). Not thread-safe; one build per process at a time. }

interface

uses
  System.SysUtils,
  DRagLint.FieldRepo.RegenBuild,  // dl:ok uses-global-census@618f -- REVIEWED 2026-12-03 INT-165: shares the regen-build journal/batch constants on purpose (one journal format)
  DRagLint.FieldRepo.RegenVerifyFb,
  DRagLint.PipeMod.RegenAdapter;

type
  /// <summary>What regen-build is asked to do.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenBuildFb.pas) ?, DRagLint.CLI.RepoRegen.RunRepoRegenBuild (DRagLint.CLI.RepoRegen.pas), DRagLint.FieldRepo.RegenBuildFb.RunRegenBuild (DRagLint.FieldRepo.RegenBuildFb.pas) ?, DRagLint.FieldRepo.RegenBuildFb.TBuild.Create (DRagLint.FieldRepo.RegenBuildFb.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI.RepoRegen, DRagLint.FieldRepo.RegenBuildFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgBuildOptions = record
    /// <summary>--plan-dir: the reviewed plan directory.</summary>
    PlanDir: string;
    /// <summary>--source: FireDAC string of the source (required when the plan was made against one).</summary>
    Source: string;
    /// <summary>--target: FireDAC string naming the NEW local database file.</summary>
    Target: string;
    /// <summary>--seed-dir: folder of TABLE.csv files (required when the load map has a seed table).</summary>
    SeedDir: string;
    /// <summary>--apply: build; without it nothing is written (dry run).</summary>
    Apply: Boolean;
    /// <summary>Rows per batch handed from the row source to the row sink; 0 = RG_BATCH_ROWS.</summary>
    BatchRows: Integer;
    /// <summary>Test seam: wraps the row sink (positive controls); nil = the Firebird sink as is.</summary>
    WrapSink: TFunc<IRegenRowSink, IRegenRowSink>;
    /// <summary>--via-modules (1.67, opt-in): the rows move through data modules (dl-data-firebird for the source and
    /// the target, dl-data-csv for seeds) with one durable batch per transaction and a BATCH journal line each;
    /// False = the in-engine pump, exactly as before.</summary>
    ViaModules: Boolean;
    /// <summary>Test seam for ViaModules: makes the link to a module of a kind ('firebird', 'csv'); nil, or a nil
    /// result, = spawn the module exe installed beside the engine (modules\dl-data-KIND.exe).</summary>
    ModuleLink: TPipeModLinkFactory;
  end;

  /// <summary>One loaded table.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.Load (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.PumpJournaled (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.RegenBuildFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgBuildTable = record
    /// <summary>Table name.</summary>
    Table: string;
    /// <summary>source / seed.</summary>
    From: string;
    /// <summary>Rows the source held in the load snapshot (seed: rows in the file).</summary>
    SourceRows: Int64;
    /// <summary>Rows written to the target.</summary>
    Written: Int64;
    /// <summary>Rows the plan counted at plan time (-1 unknown).</summary>
    PlanRows: Int64;
  end;

  /// <summary>The outcome of RunRegenBuild.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.RegenBuildFb.pas) ?, DRagLint.CLI.RepoRegen.RunRepoRegenBuild (DRagLint.CLI.RepoRegen.pas) ?, DRagLint.FieldRepo.RegenBuildFb.RunRegenBuild (DRagLint.FieldRepo.RegenBuildFb.pas) ?, DRagLint.FieldRepo.RegenBuildFb.TBuild.Create (DRagLint.FieldRepo.RegenBuildFb.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.Run (DRagLint.FieldRepo.RegenBuildFb.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI.RepoRegen, DRagLint.FieldRepo.RegenBuildFb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRgBuildResult = record
    /// <summary>The plan hash.</summary>
    PlanHash: string;
    /// <summary>True when --apply created the target.</summary>
    Created: Boolean;
    /// <summary>The loaded tables in load order.</summary>
    Tables: TArray<TRgBuildTable>;
    /// <summary>True when regen-verify ran after the build.</summary>
    Verified: Boolean;
    /// <summary>The verify result (when Verified).</summary>
    Verify: TRgVerifyResult;
    /// <summary>'' or what failed (step + message).</summary>
    Failed: string;
    /// <summary>0 built and verified / dry run without BLOCKED; 1 verify findings / dry run with BLOCKED; 2 refused or
    /// failed.</summary>
    ExitCode: Integer;
  end;

/// <summary>repo regen-build: dry run, or (Apply) the build of a NEW database from a plan directory.</summary>
/// <param name="pOptions">The flags.</param>
/// <param name="pLog">Receives every report line (also journaled when Apply); may be nil.</param>
/// <returns>The outcome; refusals and failures are reported in Failed with ExitCode 2, never raised.</returns>
/// <remarks>
/// Refused (nothing written): a plan directory that does not match its hash; a source other than the plan's,
/// or one whose schema changed since the plan; a target that exists, is remote, relative, the source, or carries
/// OpenMode / CreateDatabase / DropDatabase; seed tables without --seed-dir; not enough disk space. The source is read
/// only (read-only SNAPSHOT transactions). Not thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoRegen.RunRepoRegenBuild (DRagLint.CLI.RepoRegen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenBuildFb.TBuild.Create, DRagLint.FieldRepo.RegenBuildFb.TBuild.Run</para>
/// <para>Returns: VBuild.Run</para>
/// <seealso cref="DRagLint.FieldRepo.RegenBuildFb.TBuild.Create"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuildFb.TBuild.Run"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRegenBuild(const pOptions: TRgBuildOptions; const pLog: TProc<string>): TRgBuildResult;

/// <summary>repo regen-build --discard: deletes a target this plan created (spec 5.6).</summary>
/// <param name="pPlanDir">The plan directory whose journal created the target.</param>
/// <param name="pTarget">FireDAC string naming the target file.</param>
/// <returns>The deleted file.</returns>
/// <exception cref="ERgBuildError">The journal does not say this plan created that file (or it was discarded since),
/// the target is not a local file, or it does not exist.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoRegen.RunRepoRegenBuild (DRagLint.CLI.RepoRegen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.RegenBuild.ConnDatabase, DRagLint.FieldRepo.RegenBuild.JournalLine, DRagLint.FieldRepo.RegenBuild.JournalOwnsTarget, DRagLint.FieldRepo.RegenBuild.TargetRefusal, DRagLint.FieldRepo.RegenBuildFb.AddJournalLine, DRagLint.FieldRepo.RegenBuildFb.OldJournalText, DRagLint.FieldRepo.RegenPlan.CheckPlanDir, System.SysUtils.Exception.Create/1, System.SysUtils.Exception.CreateFmt, System.SysUtils.ExpandFileName, System.SysUtils.Format/2, System.SysUtils.Now, System.SysUtils.TEncoding.GetString/1, System.SysUtils.TEncoding.GetUTF8</para>
/// <para>Returns: ExpandFileName(ConnDatabase(pTarget))</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 22 lines (full implementation)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.ConnDatabase"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.JournalLine"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.JournalOwnsTarget"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuild.TargetRefusal"/>
/// <seealso cref="DRagLint.FieldRepo.RegenBuildFb.AddJournalLine"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DiscardRegenTarget(const pPlanDir, pTarget: string): string;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.Variants,
  System.Diagnostics,
  System.Generics.Collections,
  Data.DB,
  FireDAC.Stan.Intf,
  FireDAC.Stan.Option,
  FireDAC.Stan.Param,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.FB,
  FireDAC.DApt,
  FireDAC.Comp.Client,
  DRagLint.Sql.FbConnString,
  DRagLint.PipeMod.Driver,
  DRagLint.FieldRepo.FbSchemaRead,
  DRagLint.FieldRepo.RegenProc,
  DRagLint.FieldRepo.RegenPlan,  // dl:ok uses-global-census@677d -- REVIEWED 2026-12-03 INT-165: shares the regen-plan file-name constants on purpose (one plan directory layout)
  DRagLint.FieldRepo.RegenVerify,
  DRagLint.Core.DirWalk;

const
  EXIT_OK = 0;
  EXIT_DIFF = 1;
  EXIT_REFUSED = 2;
  DEFAULT_PAGE_SIZE = 8192;
  SPACE_FACTOR = 2;
  SHOWN_SQL = 160;
  CRLF = #13#10;
  CHARSET_NONE = 'NONE';
  CHARSET_UTF8 = 'UTF8';
  { the character set PSQL was compiled under: a literal takes the attachment's charset and records a dependency on its
    collation (type 17), so procedural objects are compiled again under the charset their source dependencies name }
  SQL_PSQL_CHARSET = 'SELECT TRIM(CS.RDB$CHARACTER_SET_NAME), COUNT(*) FROM RDB$DEPENDENCIES D ' +
    'JOIN RDB$COLLATIONS C ON C.RDB$COLLATION_NAME = D.RDB$DEPENDED_ON_NAME ' +
    'JOIN RDB$CHARACTER_SETS CS ON CS.RDB$CHARACTER_SET_ID = C.RDB$CHARACTER_SET_ID ' +
    'WHERE D.RDB$DEPENDED_ON_TYPE = 17 AND D.RDB$DEPENDENT_TYPE IN (1, 2, 5, 15, 18, 19) GROUP BY 1 ORDER BY 2 DESC, 1';
  F_DOMAINS = '10-domains.sql';
  F_TABLES = '20-tables.sql';
  F_SEQUENCES = '25-generators.sql';
  F_POST_LOAD: array[0..4] of string = ('40-keys.sql', '45-computed.sql', '50-checks.sql', '55-fks.sql', '57-indices.sql');
  F_LAST: array[0..2] of string = ('70-procedural.sql', '80-grants.sql', '90-comments.sql');
  SQL_PAGE_SIZE = 'SELECT MON$PAGE_SIZE FROM MON$DATABASE';
  SQL_DB_INFO = 'SELECT TRIM(RDB$CHARACTER_SET_NAME), RDB$DESCRIPTION FROM RDB$DATABASE';
  SQL_USER_SEQUENCES = 'SELECT TRIM(RDB$GENERATOR_NAME) FROM RDB$GENERATORS WHERE COALESCE(RDB$SYSTEM_FLAG, 0) = 0 ' +
    'ORDER BY 1';
  SQL_IDENTITIES = 'SELECT TRIM(RDB$RELATION_NAME), TRIM(RDB$FIELD_NAME), TRIM(RDB$GENERATOR_NAME) FROM ' +
    'RDB$RELATION_FIELDS WHERE RDB$IDENTITY_TYPE IS NOT NULL ORDER BY 1, 2';
  SQL_HAS_FIELDS_INFO = 'SELECT COUNT(*) FROM RDB$RELATIONS WHERE TRIM(RDB$RELATION_NAME) = ''DL_FIELDS_INFO''';
  { integer (SMALLINT 7, INTEGER 8, BIGINT 16, scale 0) key columns whose DL_FIELDS_INFO row names a generator that exists }
  SQL_FIELDS_SEQUENCES = 'SELECT TRIM(I.TABLE_NAME), TRIM(I.FIELD_NAME), TRIM(I.SEQUENCE_NAME) FROM DL_FIELDS_INFO I ' +
    'JOIN RDB$RELATION_FIELDS RF ON TRIM(RF.RDB$RELATION_NAME) = TRIM(I.TABLE_NAME) AND TRIM(RF.RDB$FIELD_NAME) = ' +
    'TRIM(I.FIELD_NAME) JOIN RDB$FIELDS F ON F.RDB$FIELD_NAME = RF.RDB$FIELD_SOURCE JOIN RDB$GENERATORS G ON ' +
    'TRIM(G.RDB$GENERATOR_NAME) = TRIM(I.SEQUENCE_NAME) WHERE COALESCE(TRIM(I.SEQUENCE_NAME), '''') <> '''' AND ' +
    'F.RDB$FIELD_TYPE IN (7, 8, 16) AND COALESCE(F.RDB$FIELD_SCALE, 0) = 0 ORDER BY 1, 2, 3';
  SQL_USER_INDICES = 'SELECT TRIM(RDB$INDEX_NAME) FROM RDB$INDICES WHERE COALESCE(RDB$SYSTEM_FLAG, 0) = 0 AND ' +
    'COALESCE(RDB$INDEX_INACTIVE, 0) = 0 ORDER BY 1';
  INCOMPLETE_MARK = 'drag-lint regen-build INCOMPLETE plan ';
  SQL_ARRAY_COLUMNS = 'SELECT TRIM(RF.RDB$RELATION_NAME), TRIM(RF.RDB$FIELD_NAME) FROM RDB$RELATION_FIELDS RF ' +
    'JOIN RDB$FIELDS F ON F.RDB$FIELD_NAME = RF.RDB$FIELD_SOURCE WHERE COALESCE(F.RDB$DIMENSIONS, 0) > 0 ' +
    'AND COALESCE(RF.RDB$SYSTEM_FLAG, 0) = 0 ORDER BY 1, 2';

type
  { ---- the Firebird row source: one read-only SNAPSHOT over the whole load ---- }
  TFbRowSource = class(TInterfacedObject, IRegenRowSource)
  private
    FConn: TFDConnection;
    FTx: TFDTransaction;
    FQuery: TFDQuery;
  public
    constructor Create(pConn: TFDConnection);
    destructor Destroy; override;
    procedure BeginLoad;
    function OpenTable(const pLoad: TRgLoad): Int64;
    function ReadBatch(pMax: Integer; var pBatch: TRgRowBatch): Boolean;
    procedure CloseTable;
    procedure EndLoad;
  end;

  { ---- the seed CSV row source ---- }
  TCsvRowSource = class(TInterfacedObject, IRegenRowSource)
  private
    FDir: string;
    FRows: TArray<TArray<Variant>>;
    FMap: TArray<Integer>;
    FNext: Integer;
  public
    constructor Create(const pDir: string);
    procedure BeginLoad;
    function OpenTable(const pLoad: TRgLoad): Int64;
    function ReadBatch(pMax: Integer; var pBatch: TRgRowBatch): Boolean;
    procedure CloseTable;
    procedure EndLoad;
  end;

  { ---- the Firebird row sink: one prepared insert per row, one commit per table ---- }
  TFbRowSink = class(TInterfacedObject, IRegenRowSink)
  private
    FConn: TFDConnection;
    FTx: TFDTransaction;
    FWritten: Int64;
    FTable: string;
    FIdentityAlways: Boolean;
    FNames: TArray<string>;
    { one prepared insert per pattern of zero-length BLOB columns ('' = none): such a column gets the literal '' }
    FInserts: TObjectDictionary<string, TFDQuery>;
    function InsertFor(const pEmpty: string): TFDQuery;
  public
    constructor Create(pConn: TFDConnection);
    destructor Destroy; override;
    procedure OpenTable(const pLoad: TRgLoad);
    procedure WriteBatch(const pBatch: TRgRowBatch);
    function CloseTable: Int64;
  end;

function IsStringType(pType: TFieldType): Boolean;
begin
  Result := pType in [ftString, ftWideString, ftFixedChar, ftFixedWideChar];
end;

function IsBlobType(pType: TFieldType): Boolean;
begin
  Result := pType in [ftBlob, ftMemo, ftWideMemo, ftGraphic, ftFmtMemo, ftOraBlob, ftOraClob];
end;

function SelectList(const pLoad: TRgLoad): string;
var
  VParts: TArray<string>;
begin
  VParts := nil;
  for var VColumn in LoadedColumns(pLoad) do
    VParts := VParts + [VColumn.Expression];
  Result := string.Join(', ', VParts);
end;

function NewTx(pConn: TFDConnection; pReadOnly: Boolean): TFDTransaction;
begin
  Result := TFDTransaction.Create(nil);
  Result.Connection := pConn;
  Result.Options.ReadOnly := pReadOnly;
  Result.Options.Isolation := if pReadOnly then xiSnapshot else xiReadCommitted;
  Result.Options.AutoStart := False;
  Result.Options.AutoStop := False;
  Result.Options.AutoCommit := False;
  Result.Options.DisconnectAction := xdRollback;
end;

function NewQuery(pConn: TFDConnection; pTx: TFDTransaction; const pSql: string; pParams: Boolean): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := pConn;
  Result.Transaction := pTx;
  Result.ResourceOptions.ParamCreate := pParams;
  Result.ResourceOptions.ParamExpand := pParams;
  Result.ResourceOptions.MacroCreate := False;
  Result.ResourceOptions.MacroExpand := False;
  Result.ResourceOptions.EscapeExpand := False;
  Result.FetchOptions.Unidirectional := True;
  Result.SQL.Text := pSql;
end;

{ TFbRowSource }

constructor TFbRowSource.Create(pConn: TFDConnection);
begin
  inherited Create;
  FConn := pConn;
  FTx := NewTx(pConn, True);
end;

destructor TFbRowSource.Destroy;
begin
  FQuery.Free;
  if FTx.Active then
    FTx.Rollback;
  FTx.Free;
  inherited;
end;

procedure TFbRowSource.BeginLoad;
begin
  FTx.StartTransaction;
end;

function TFbRowSource.OpenTable(const pLoad: TRgLoad): Int64;
var
  VCount: TFDQuery;
  VOrder: TArray<string>;
begin
  VCount := NewQuery(FConn, FTx, 'SELECT COUNT(*) FROM ' + QuoteName(pLoad.Table), False);
  try
    VCount.Open;
    Result := VCount.Fields[0].AsLargeInt;
  finally
    VCount.Free;
  end;
  VOrder := nil;
  for var VKey in pLoad.OrderBy do
    VOrder := VOrder + [QuoteName(VKey)];
  FreeAndNil(FQuery);
  FQuery := NewQuery(FConn, FTx, 'SELECT ' + SelectList(pLoad) + ' FROM ' + QuoteName(pLoad.Table) +
    (if VOrder = nil then '' else ' ORDER BY ' + string.Join(', ', VOrder)), False);
  FQuery.Open;
end;

function TFbRowSource.ReadBatch(pMax: Integer; var pBatch: TRgRowBatch): Boolean;
var
  VRow: TArray<Variant>;
begin
  pBatch.Types := nil;
  for var i := 0 to FQuery.FieldCount - 1 do
    pBatch.Types := pBatch.Types + [FQuery.Fields[i].DataType];
  pBatch.Rows := nil;
  while (not FQuery.Eof) and (Length(pBatch.Rows) < pMax) do
  begin
    SetLength(VRow, FQuery.FieldCount);
    for var i := 0 to FQuery.FieldCount - 1 do
      { text through AsString: TField.Value of a CHARACTER SET NONE column over the UTF8 connection handed back its
        bytes as UTF-16 (rehearsal 2026-12-02, SALARY_HISTORY.UPDATER_ID) }
      if FQuery.Fields[i].IsNull then
        VRow[i] := Null
      else if IsBlobType(FQuery.Fields[i].DataType) and (Length(FQuery.Fields[i].AsBytes) = 0) then
        VRow[i] := '' { a zero-length BLOB, not NULL: the sink writes it as the literal '' (v166 RG-C) }
      else if IsStringType(FQuery.Fields[i].DataType) then
        VRow[i] := FQuery.Fields[i].AsString
      else
        VRow[i] := FQuery.Fields[i].Value;
    pBatch.Rows := pBatch.Rows + [VRow];
    VRow := nil;
    FQuery.Next;
  end;
  Result := Length(pBatch.Rows) > 0;
end;

procedure TFbRowSource.CloseTable;
begin
  FreeAndNil(FQuery);
end;

procedure TFbRowSource.EndLoad;
begin
  if FTx.Active then
    FTx.Rollback; { read only: nothing to commit }
end;

{ TCsvRowSource }

constructor TCsvRowSource.Create(const pDir: string);
begin
  inherited Create;
  FDir := pDir;
end;

procedure TCsvRowSource.BeginLoad;
begin
  { a seed folder has no transaction }
end;

function TCsvRowSource.OpenTable(const pLoad: TRgLoad): Int64;
var
  VHeader: TArray<string>;
  VFile: string;
  VColumns: TArray<TRgLoadColumn>;
begin
  VFile := '';
  for var VPath in TDirectory.GetFiles(FDir, '*.csv') do
    if SameText(ChangeFileExt(ExtractFileName(VPath), ''), pLoad.Table) then
      VFile := VPath;
  if VFile = '' then
    raise ERgBuildError.CreateFmt('seed %s.csv not found in %s', [pLoad.Table, FDir]);
  FRows := ReadSeedCsv(VFile, VHeader);
  VColumns := LoadedColumns(pLoad);
  if Length(VHeader) <> Length(VColumns) then
    raise ERgBuildError.CreateFmt('seed %s has %d column(s), the table loads %d', [VFile, Length(VHeader), Length(VColumns)]);
  FMap := nil;
  for var VColumn in VColumns do
  begin
    var VAt := -1;
    for var i := 0 to High(VHeader) do
      if SameText(VHeader[i], VColumn.Name) then
        VAt := i;
    if VAt < 0 then
      raise ERgBuildError.CreateFmt('seed %s has no column %s', [VFile, VColumn.Name]);
    FMap := FMap + [VAt];
  end;
  FNext := 0;
  Result := Length(FRows);
end;

function TCsvRowSource.ReadBatch(pMax: Integer; var pBatch: TRgRowBatch): Boolean;
var
  VRow: TArray<Variant>;
begin
  pBatch.Types := nil;
  for var i := 0 to High(FMap) do
    pBatch.Types := pBatch.Types + [ftWideString];
  pBatch.Rows := nil;
  while (FNext <= High(FRows)) and (Length(pBatch.Rows) < pMax) do
  begin
    SetLength(VRow, Length(FMap));
    for var i := 0 to High(FMap) do
      VRow[i] := FRows[FNext][FMap[i]];
    pBatch.Rows := pBatch.Rows + [VRow];
    VRow := nil;
    Inc(FNext);
  end;
  Result := Length(pBatch.Rows) > 0;
end;

procedure TCsvRowSource.CloseTable;
begin
  FRows := nil;
end;

procedure TCsvRowSource.EndLoad;
begin
  { nothing held }
end;

{ TFbRowSink }

constructor TFbRowSink.Create(pConn: TFDConnection);
begin
  inherited Create;
  FConn := pConn;
  FTx := NewTx(pConn, False);
  FInserts := TObjectDictionary<string, TFDQuery>.Create([doOwnsValues]);
end;

destructor TFbRowSink.Destroy;
begin
  FInserts.Free;
  if FTx.Active then
    FTx.Rollback;
  FTx.Free;
  inherited;
end;

procedure TFbRowSink.OpenTable(const pLoad: TRgLoad);
begin
  FTable := pLoad.Table;
  FIdentityAlways := pLoad.IdentityAlways;
  FNames := nil;
  for var VColumn in LoadedColumns(pLoad) do
    FNames := FNames + [QuoteName(VColumn.Name)];
  FInserts.Clear;
  FWritten := 0;
  FTx.StartTransaction;
end;

{ pEmpty: one character per column, '1' = a zero-length BLOB in this row; '' = none. Such a column gets the literal ''
  instead of a parameter: FireDAC's Firebird wrapper binds a parameter whose data pointer is nil (no bytes) as NULL
  (rehearsal 2026-12-03, ORM3 TOOLS.IMAGE: 80 zero-length BLOBs came back NULL). The literal takes the column's own
  sub-type and character set, so no other parameter changes its described type. }
function TFbRowSink.InsertFor(const pEmpty: string): TFDQuery;
var
  VValues: TArray<string>;
begin
  if FInserts.TryGetValue(pEmpty, Result) then
    Exit;
  VValues := nil;
  for var i := 0 to High(FNames) do
    VValues := VValues + [if (pEmpty <> '') and (pEmpty[i + 1] = '1') then '''''' else ':P' + IntToStr(i)];
  Result := NewQuery(FConn, FTx, 'INSERT INTO ' + QuoteName(FTable) + ' (' + string.Join(', ', FNames) + ')' +
    (if FIdentityAlways then ' OVERRIDING SYSTEM VALUE' else '') + ' VALUES (' + string.Join(', ', VValues) + ')', True);
  FInserts.Add(pEmpty, Result);
end;

function WideType(pType: TFieldType): TFieldType;
begin
  case pType of
    ftString:
      Result := ftWideString;
    ftFixedChar:
      Result := ftFixedWideChar;
  else
    Result := pType;
  end;
end;

procedure TFbRowSink.WriteBatch(const pBatch: TRgRowBatch);
var
  VQuery: TFDQuery;
  VEmpty: string;
  VParam: TFDParam;
begin
  { ONE ROW PER EXECUTE of the prepared insert, never Array DML: a FireDAC Array DML batch (ArraySize > 1) over Firebird 4
    wrote a CHARACTER SET NONE VARCHAR next to TIMESTAMP / NUMERIC / DOUBLE parameters as its bytes read as UTF-16
    (rehearsal 2026-12-02, employee.fdb SALARY_HISTORY.UPDATER_ID 'admin2' -> 12 octets; RegenBuildTests L30). The same
    load row by row is byte-exact. Text goes as a WIDE parameter with a UnicodeString value. }
  for var VRow in pBatch.Rows do
  begin
    VEmpty := StringOfChar('0', Length(VRow));
    for var i := 0 to High(VRow) do
      if IsBlobType(pBatch.Types[i]) and VarIsStr(VRow[i]) and (VarToStr(VRow[i]) = '') then
        VEmpty[i + 1] := '1';
    if not VEmpty.Contains('1') then
      VEmpty := '';
    VQuery := InsertFor(VEmpty);
    VQuery.Params.ArraySize := 1;
    for var i := 0 to High(VRow) do
    begin
      if (VEmpty <> '') and (VEmpty[i + 1] = '1') then
        Continue;
      VParam := VQuery.ParamByName('P' + IntToStr(i));
      if IsStringType(pBatch.Types[i]) and not VarIsNull(VRow[i]) then
        VParam.AsWideString := VarToStr(VRow[i])
      else
      begin
        VParam.DataType := WideType(pBatch.Types[i]);
        VParam.Value := VRow[i];
      end;
    end;
    VQuery.ExecSQL;
    Inc(FWritten);
  end;
end;

function TFbRowSink.CloseTable: Int64;
begin
  FTx.Commit;
  FInserts.Clear;
  Result := FWritten;
end;

{ ---- connections ------------------------------------------------------------------------------------------------- }

{ pCharset <> '': the connection character set -- on create FireDAC also makes it the DATABASE default, so the build
  creates with the source's default (rehearsal 2026-12-02: UTF8 instead of NONE gave PSQL a dependency on UTF8) }
function OpenFb(const pConnection: string; pCreate: Boolean; pPageSize: Integer; const pCharset: string = ''): TFDConnection;
var
  VParams: TStringList;
begin
  RequireFbConnectionSafe(pConnection);
  Result := TFDConnection.Create(nil);
  try
    VParams := TStringList.Create;
    try
      for var VPair in pConnection.Split([';'], TStringSplitOptions.ExcludeEmpty) do
        if VPair.Contains('=') then
          VParams.Add(Trim(Copy(VPair, 1, Pos('=', VPair) - 1)) + '=' + Trim(Copy(VPair, Pos('=', VPair) + 1, MaxInt)));
      if VParams.IndexOfName('DriverID') < 0 then
        VParams.Add('DriverID=FB');
      if pCharset <> '' then
        VParams.Values['CharacterSet'] := pCharset
      else if VParams.IndexOfName('CharacterSet') < 0 then
        VParams.Add('CharacterSet=UTF8');
      if pCreate then
      begin
        VParams.Add('OpenMode=Create');
        VParams.Add('PageSize=' + IntToStr(pPageSize));
        VParams.Add('SQLDialect=3');
      end;
      Result.Params.Assign(VParams);
    finally
      VParams.Free;
    end;
    Result.LoginPrompt := False;
    Result.ResourceOptions.MacroCreate := False;
    Result.ResourceOptions.MacroExpand := False;
    Result.ResourceOptions.EscapeExpand := False;
    Result.ResourceOptions.ParamCreate := False;
    Result.ResourceOptions.ParamExpand := False;
    Result.Open;
  except
    on E: Exception do
    begin
      Result.Free;
      { RG-DIALECT (v166 RG-C): refused before anything is created, with the plain reason }
      if FbDialectRefusal(E.Message, ConnDatabase(pConnection)) <> '' then
        Exception.RaiseOuterException(ERgBuildError.Create(FbDialectRefusal(E.Message, ConnDatabase(pConnection))));
      raise;
    end;
  end;
end;

function Scalar(pConn: TFDConnection; const pSql: string): Variant;
begin
  Result := pConn.ExecSQLScalar(pSql);
end;

function Column(pConn: TFDConnection; const pSql: string): TArray<TArray<string>>;
var
  VQuery: TFDQuery;
  VRow: TArray<string>;
begin
  Result := nil;
  VQuery := NewQuery(pConn, nil, pSql, False);
  try
    VQuery.Open;
    while not VQuery.Eof do
    begin
      VRow := nil;
      for var i := 0 to VQuery.FieldCount - 1 do
        VRow := VRow + [VQuery.Fields[i].AsString];
      Result := Result + [VRow];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

function SqlLiteral(const pText: string): string;
begin
  Result := '''' + StringReplace(pText, '''', '''''', [rfReplaceAll]) + '''';
end;

function Shown(const pSql: string): string;
begin
  Result := StringReplace(StringReplace(pSql, #13, ' ', [rfReplaceAll]), #10, ' ', [rfReplaceAll]);
  if Length(Result) > SHOWN_SQL then
    Result := Copy(Result, 1, SHOWN_SQL) + '...';
end;

{ one line of the journal: a control character becomes a question mark }
function OneLine(const pText: string): string;
begin
  Result := pText;
  for var i := 1 to Length(Result) do
    if (Result[i] = #127) or ((Result[i] < #32) and (Result[i] <> #9)) then
      Result[i] := '?';
end;

{ the text as a journal up to 2.9 has it: a question mark for every letter above 126 }
function OldJournalText(const pText: string): string;
begin
  Result := OneLine(pText);
  for var i := 1 to Length(Result) do
    if Result[i] > #126 then
      Result[i] := '?';
end;

{ The journal is UTF-8 without a byte order mark since 2.10, so a journal of an older version stays readable and can go on. }
procedure AddJournalLine(const pFile, pLine: string);
begin
  var VBytes: TBytes := TEncoding.UTF8.GetBytes(pLine + CRLF);
  var VStream: TFileStream := TFileStream.Create(pFile, (if TFile.Exists(pFile) then fmOpenReadWrite else fmCreate) or fmShareDenyWrite);
  try
    VStream.Seek(0, soEnd);
    VStream.WriteBuffer(VBytes, Length(VBytes));
  finally
    VStream.Free;
  end;
end;

{ ---- the build ---------------------------------------------------------------------------------------------------- }

type
  TBuild = class  // dl:ok high-response@4f22 -- REVIEWED 2026-12-02 v165 RG-B: the build orchestrator: one method per spec step, kept in one class so the journal and the error step are shared
  private
    FOpt: TRgBuildOptions;
    FLog: TProc<string>;
    FPlan: TRgPlanDir;
    FJournal: string;
    FSourceFile, FTargetFile: string;
    FSource, FTarget: TFDConnection;
    FPageSize: Integer;
    FCharset, FDescription, FPsqlCharset: string;
    FResult: TRgBuildResult;
    FStep: string;
    procedure Say(const pText: string);
    procedure Journal(const pWord, pDetail: string);
    function Refusal: string;
    procedure ReadSource;
    procedure RefuseArrays;
    procedure DryRun;
    procedure WriteDropped;
    procedure CreateTarget;
    procedure RunFileInOneTx(const pName: string);
    procedure RunFileEach(const pName: string);
    procedure Load;
    function LinkTo(const pKind: string): IPipeModLink;
    procedure ModuleLog(const pLine: string);
    procedure PumpJournaled(const pFrom: IRegenRowSource; const pSink: IRegenRowSink; const pLoad: TRgLoad);
    procedure LoadViaModules;
    procedure SetSequences;
    procedure SetIdentities;
    procedure SetSequencesFromData;
    procedure SetStatistics;
  public
    constructor Create(const pOptions: TRgBuildOptions; const pLog: TProc<string>);
    destructor Destroy; override;
    function Run: TRgBuildResult;
  end;

constructor TBuild.Create(const pOptions: TRgBuildOptions; const pLog: TProc<string>);
begin
  inherited Create;
  FOpt := pOptions;
  if FOpt.BatchRows <= 0 then
    FOpt.BatchRows := RG_BATCH_ROWS;
  FLog := pLog;
  FPageSize := DEFAULT_PAGE_SIZE;
  FResult := Default(TRgBuildResult);
end;

destructor TBuild.Destroy;
begin
  FTarget.Free;
  FSource.Free;
  inherited;
end;

procedure TBuild.Say(const pText: string);
begin
  if Assigned(FLog) then
    FLog(pText);
end;

procedure TBuild.Journal(const pWord, pDetail: string);
var
  VLine: string;
begin
  VLine := JournalLine(Now, pWord, OneLine(pDetail));
  Say(VLine);
  if FJournal <> '' then
    AddJournalLine(FJournal, VLine);
end;

function TBuild.Refusal: string;  // dl:ok too-many-exit-points@f224 -- REVIEWED 2026-12-02 v165 RG-B: a refusal chain: each guard returns its own printable reason, in the order the owner reads them; REVIEWED 2026-12-15 v169 INT-ROLL7: +1 guard (--via-modules without the module exe) with its own reason
var
  VHasSeed: Boolean;
begin
  if FOpt.PlanDir = '' then
    Exit('give --plan-dir <plan directory> (written by repo regen-plan)');
  if FOpt.Target = '' then
    Exit('give --target with Database=<new local file> (and the user name / password keys)');
  FPlan := ReadPlanDir(FOpt.PlanDir);
  FResult.PlanHash := FPlan.Hash;
  if FPlan.HasSource and (FOpt.Source = '') then
    Exit('the plan was made against ' + FPlan.SourceName + ': give --source for it');
  if not FPlan.HasSource and (FOpt.Source <> '') then
    Exit('the plan was made without a source: drop --source or write the plan again with it');
  FSourceFile := ConnDatabase(FOpt.Source);
  if FPlan.HasSource and not SameText(ExpandFileName(FSourceFile), ExpandFileName(FPlan.SourceName)) then
    Exit('--source names ' + FSourceFile + ', the plan was made against ' + FPlan.SourceName);
  RequireFbConnectionSafe(FOpt.Target);
  Result := TargetRefusal(FOpt.Target, FSourceFile);
  if Result <> '' then
    Exit;
  FTargetFile := ExpandFileName(ConnDatabase(FOpt.Target));
  if TFile.Exists(FTargetFile) then
    Exit('the target exists: ' + FTargetFile + ' -- regen-build only creates a NEW file and never overwrites one');
  if not TDirectory.Exists(ExtractFileDir(FTargetFile)) then
    Exit('the target folder does not exist: ' + ExtractFileDir(FTargetFile));
  VHasSeed := False;
  for var VLoad in FPlan.Loads do
    VHasSeed := VHasSeed or (VLoad.From = RG_FROM_SEED);
  if VHasSeed and ((FOpt.SeedDir = '') or not TDirectory.Exists(FOpt.SeedDir)) then
    Exit('the load map has seed tables: give --seed-dir <folder of TABLE.csv>');
  if FOpt.ViaModules and not Assigned(FOpt.ModuleLink) and (PmFindModuleExe(PM_KIND_FIREBIRD) = '') then
    Exit('--via-modules: dl-data-' + PM_KIND_FIREBIRD + '.exe is not installed in ' +
      TPath.Combine(ExtractFileDir(ParamStr(0)), 'modules') + ' -- build without --via-modules, or install the modules');
end;

procedure TBuild.ReadSource;
var
  VModel: TFbSchemaModel;
  VExtract: TRgExtract;
  VCounts: TArray<TRgTableCount>;
  VInfo: TArray<TArray<string>>;
begin
  if not FPlan.HasSource then
    Exit;
  FSource := OpenFb(FOpt.Source, False, 0);
  ReadSourceForPlan(FSource, VModel, VExtract, VCounts);
  if THashSHA2.GetHashString(SchemaFactsText(VModel)) <> FPlan.SourceFactsHash then
    raise ERgBuildError.Create('the source schema changed since the plan was written (its facts hash differs): ' +
      'write the plan again and review it');
  RefuseArrays;
  FPageSize := Scalar(FSource, SQL_PAGE_SIZE);
  VInfo := Column(FSource, SQL_PSQL_CHARSET);
  FPsqlCharset := if Length(VInfo) > 0 then VInfo[0][0] else CHARSET_NONE;
  VInfo := Column(FSource, SQL_DB_INFO);
  if Length(VInfo) > 0 then
  begin
    FCharset := VInfo[0][0];
    FDescription := VInfo[0][1];
  end;
end;

{ the repository holds no array dimensions (schema 8), so the plan declares an ARRAY column as its element type: the
  load would truncate or fail half-way (rehearsal 2026-12-02, employee.fdb JOB.LANGUAGE_REQ). Refuse before anything
  is written. }
procedure TBuild.RefuseArrays;
var
  VLoaded: TArray<string>;
begin
  VLoaded := nil;
  for var VRow in Column(FSource, SQL_ARRAY_COLUMNS) do
    for var VLoad in FPlan.Loads do
      if (VLoad.Table = VRow[0]) and (VLoad.From = RG_FROM_SOURCE) then
        for var VColumn in LoadedColumns(VLoad) do
          if VColumn.Name = VRow[1] then
            VLoaded := VLoaded + [VRow[0] + '.' + VRow[1]];
  if VLoaded <> nil then
    raise ERgBuildError.Create('ARRAY column(s) cannot be regenerated in 1.65 (the repository has no array dimensions; ' +
      'the plan would declare the element type and lose the data): ' + string.Join(', ', VLoaded));
end;

procedure TBuild.DryRun;
begin
  Say('regen-build DRY RUN (nothing is written; add --apply to build)');
  Say('plan ' + FPlan.Dir + ', hash ' + FPlan.Hash);
  Say('source ' + (if FPlan.HasSource then FPlan.SourceName else '(none: seeds only)') + ', page size ' +
    IntToStr(FPageSize) + ', default character set ' + (if FCharset = '' then CHARSET_NONE else FCharset));
  Say('target ' + FTargetFile + ' (does not exist: would be created)');
  for var VFile in FPlan.SqlFiles do
    Say(Format('  step %s: %d statement(s)', [VFile.Name, Length(VFile.Statements)]));
  for var VLoad in FPlan.Loads do
    if VLoad.From <> RG_FROM_EMPTY then
      Say(Format('  load %s from %s: %d column(s), plan rows %d', [VLoad.Table, VLoad.From, Length(LoadedColumns(VLoad)),
        VLoad.ExpectedRows]));
  if FOpt.ViaModules then
    Say('rows move through data modules (--via-modules): ' + PM_KIND_FIREBIRD + ' ' +
      (if Assigned(FOpt.ModuleLink) then '(test link)' else PmFindModuleExe(PM_KIND_FIREBIRD)) + ' for the source and the ' +
      'target, one transaction and one BATCH journal line per ' + IntToStr(FOpt.BatchRows) + ' rows');
  Say(Format('BLOCKED changes in the plan: %d; selected drops written to dropped\: %d', [FPlan.Blocked,
    Length(FPlan.DroppedColumns)]));
  FResult.ExitCode := if FPlan.Blocked > 0 then EXIT_DIFF else EXIT_OK;
end;

{ spec 5.3: the data of a selected drop-column goes to <plan>\dropped\TABLE.COLUMN.csv (key + value) BEFORE the build }
procedure TBuild.WriteDropped;
var
  VTx: TFDTransaction;
  VQuery: TFDQuery;
  VLines: TStringBuilder;
begin
  for var VItem in FPlan.DroppedColumns do
  begin
    var VTable := Copy(VItem, 1, Pos('.', VItem) - 1);
    var VColumn := Copy(VItem, Pos('.', VItem) + 1, MaxInt);
    var VKeys: TArray<string> := nil;
    for var VLoad in FPlan.Loads do
      if VLoad.Table = VTable then
        VKeys := VLoad.OrderBy;
    var VNames: TArray<string> := nil;
    for var VKey in VKeys do
      VNames := VNames + [QuoteName(VKey)];
    VTx := NewTx(FSource, True);
    VQuery := NewQuery(FSource, VTx, 'SELECT ' + string.Join(', ', VNames + [QuoteName(VColumn)]) + ' FROM ' +
      QuoteName(VTable) + (if VNames = nil then '' else ' ORDER BY ' + string.Join(', ', VNames)), False);
    VLines := TStringBuilder.Create;
    try
      VTx.StartTransaction;
      VQuery.Open;
      var VHeader: TArray<string> := nil;
      for var i := 0 to VQuery.FieldCount - 1 do
        VHeader := VHeader + [CsvField(VQuery.Fields[i].FieldName)];
      VLines.Append(string.Join(',', VHeader)).Append(CRLF);
      var VRows: Int64 := 0;
      while not VQuery.Eof do
      begin
        var VFields: TArray<string> := nil;
        for var i := 0 to VQuery.FieldCount - 1 do
          VFields := VFields + [CsvField(VQuery.Fields[i].Value)];
        VLines.Append(string.Join(',', VFields)).Append(CRLF);
        Inc(VRows);
        VQuery.Next;
      end;
      var VDir := TPath.Combine(FPlan.Dir, RG_DIR_DROPPED);
      CreateFolderIfMissing(VDir);
      TFile.WriteAllText(TPath.Combine(VDir, VItem + '.csv'), VLines.ToString, TEncoding.UTF8);
      Journal('DROPPED', Format('%s: %d row(s) -> %s\%s.csv', [VItem, VRows, RG_DIR_DROPPED, VItem]));
    finally
      VLines.Free;
      VQuery.Free;
      if VTx.Active then
        VTx.Rollback; { read only: nothing to commit }
      VTx.Free;
    end;
  end;
end;

procedure TBuild.CreateTarget;
begin
  FStep := 'create';
  FTarget := OpenFb(FOpt.Target, True, FPageSize, if FCharset = '' then CHARSET_UTF8 else FCharset);
  Journal(RG_J_CREATED, Format('target=%s plan=%s page_size=%d charset=%s', [FTargetFile, FPlan.Hash, FPageSize,
    if FCharset = '' then CHARSET_UTF8 else FCharset]));
  { TAILS166-F: only after the CREATED journal line, which is what --discard checks; a failure before it must not advise --discard }
  FResult.Created := True;
  FreeAndNil(FTarget); { reopen with the UTF8 connection every later step uses }
  FTarget := OpenFb(FOpt.Target, False, 0);
  FTarget.ExecSQL('COMMENT ON DATABASE IS ' + SqlLiteral(INCOMPLETE_MARK + FPlan.Hash));
end;

procedure TBuild.RunFileInOneTx(const pName: string);
var
  VStatements: TArray<string>;
begin
  FStep := pName;
  VStatements := PlanStatements(FPlan, pName);
  FTarget.StartTransaction;
  try
    for var VSql in VStatements do
    begin
      FStep := pName + ': ' + Shown(VSql);
      FTarget.ExecSQL(VSql);
    end;
    FTarget.Commit;
  except
    FTarget.Rollback;
    raise;
  end;
  Journal('STEP', Format('%s: %d statement(s)', [pName, Length(VStatements)]));
end;

procedure TBuild.RunFileEach(const pName: string);
var
  VStatements: TArray<string>;
begin
  VStatements := PlanStatements(FPlan, pName);
  for var VSql in VStatements do
  begin
    FStep := pName + ': ' + Shown(VSql);
    FTarget.ExecSQL(VSql);
  end;
  Journal('STEP', Format('%s: %d statement(s)', [pName, Length(VStatements)]));
end;

{ ---- --via-modules (1.67 PIPEMOD-FB, SPEC-PIPEMOD 5.3) ---- }

function TBuild.LinkTo(const pKind: string): IPipeModLink;
var
  VExe: string;
begin
  Result := nil;
  if Assigned(FOpt.ModuleLink) then
    Result := FOpt.ModuleLink(pKind);
  if Result <> nil then
    Exit;
  VExe := PmFindModuleExe(pKind);
  if VExe = '' then
    raise ERgBuildError.CreateFmt('--via-modules: dl-data-%s.exe is not installed in %s', [pKind,
      TPath.Combine(ExtractFileDir(ParamStr(0)), 'modules')]);
  Result := PmProcessLink(VExe, pKind, ModuleLog);
end;

procedure TBuild.ModuleLog(const pLine: string);
begin
  Say('  module ' + pLine);
end;

procedure TBuild.PumpJournaled(const pFrom: IRegenRowSource; const pSink: IRegenRowSink; const pLoad: TRgLoad);
var
  VTable: TRgBuildTable;
begin
  VTable.Table := pLoad.Table;
  VTable.From := pLoad.From;
  VTable.PlanRows := pLoad.ExpectedRows;
  VTable.Written := PumpTableJournaled(pFrom, pSink, pLoad, FOpt.BatchRows,
    procedure(pWord, pDetail: string)
    begin
      Journal(pWord, pDetail);
    end, Default(TRgTableJournal), VTable.SourceRows);
  FResult.Tables := FResult.Tables + [VTable];
  Journal('LOAD', Format('%s from %s: %d row(s) written, %d in the source snapshot, %d at plan time', [pLoad.Table,
    pLoad.From, VTable.Written, VTable.SourceRows, VTable.PlanRows]));
  if VTable.Written <> VTable.SourceRows then
    raise ERgBuildError.CreateFmt('%s: %d row(s) written, the source holds %d', [pLoad.Table, VTable.Written,
      VTable.SourceRows]);
end;

{ The engine's own attachments are closed for the load (an embedded Firebird engine opens a database file for ONE
  process) and opened again after it; the modules read with the fbclient.dll this engine loaded. }
procedure TBuild.LoadViaModules;
var
  VJob: TPipeModJob;
  VClient: string;
  VSink: TPipeModRowSink;
  VSinkRef: IRegenRowSink;
  VFbSource, VSeedSource: TPipeModRowSource;
  VFbRef, VSeedRef, VFrom: IRegenRowSource;
  VSeedLink, VLink: IPipeModLink;
begin
  VJob := Default(TPipeModJob);
  VJob.Id := FPlan.Hash;
  VJob.PlanHash := FPlan.Hash;
  VClient := PmLoadedFbClient;
  FreeAndNil(FTarget);
  FreeAndNil(FSource);
  VSink := nil;
  try
    FStep := 'load: start the target module';
    VLink := LinkTo(PM_KIND_FIREBIRD);
    VSink := TPipeModRowSink.Create(VLink, PM_KIND_FIREBIRD, PmFbConnOf(FOpt.Target, VClient), VJob, ModuleLog);
    VLink := nil;
    VSinkRef := VSink;
    VSink.Start;
    Journal(RG_J_MODULE, 'role=sink ' + VSink.ModuleDetail);
    if Assigned(FOpt.WrapSink) then
      VSinkRef := FOpt.WrapSink(VSinkRef);
    if FPlan.HasSource then
    begin
      FStep := 'load: start the source module';
      VLink := LinkTo(PM_KIND_FIREBIRD);
      VFbSource := TPipeModRowSource.Create(VLink, PM_KIND_FIREBIRD, PmFbConnOf(FOpt.Source, VClient), VJob, ModuleLog);
      VLink := nil;
      VFbRef := VFbSource;
      VFbSource.BeginLoad;
      Journal(RG_J_MODULE, 'role=source ' + VFbSource.ModuleDetail);
    end;
    if FOpt.SeedDir <> '' then
    begin
      VSeedLink := if Assigned(FOpt.ModuleLink) then FOpt.ModuleLink(PM_KIND_CSV) else nil;
      if (VSeedLink = nil) and (PmFindModuleExe(PM_KIND_CSV) <> '') then
        VSeedLink := PmProcessLink(PmFindModuleExe(PM_KIND_CSV), PM_KIND_CSV, ModuleLog);
      if VSeedLink = nil then
      begin
        { dl-data-csv ships with PIPEMOD-CSV; until it is installed the seeds stay with the in-engine reader -- said here }
        VSeedRef := TCsvRowSource.Create(FOpt.SeedDir);
        Journal(RG_J_MODULE, 'role=seed kind=csv in-engine (dl-data-csv.exe is not installed)');
      end
      else
      begin
        var VConn := TJSONObject.Create;
        VConn.AddPair('directory', FOpt.SeedDir);
        VSeedSource := TPipeModRowSource.Create(VSeedLink, PM_KIND_CSV, VConn, VJob, ModuleLog);
        VSeedLink := nil;
        VSeedRef := VSeedSource;
        VSeedSource.BeginLoad;
        Journal(RG_J_MODULE, 'role=seed ' + VSeedSource.ModuleDetail);
      end;
    end;
    try
      for var VLoad in FPlan.Loads do
      begin
        if VLoad.From = RG_FROM_EMPTY then
          Continue;
        FStep := 'load ' + VLoad.Table;
        VFrom := if VLoad.From = RG_FROM_SEED then VSeedRef else VFbRef;
        if VFrom = nil then
          raise ERgBuildError.CreateFmt('no row source for %s (from %s)', [VLoad.Table, VLoad.From]);
        PumpJournaled(VFrom, VSinkRef, VLoad);
      end;
    finally
      if VFbRef <> nil then
        VFbRef.EndLoad;
      if VSeedRef <> nil then
        VSeedRef.EndLoad;
    end;
  finally
    { closed explicitly, not by the last reference: a WrapSink wrapper may still hold the sink here, and the module
      must have let go of the target file before the engine attaches again }
    if VSink <> nil then
      VSink.Finish;
    VSinkRef := nil;
    VFbRef := nil;
    VSeedRef := nil;
    VFrom := nil;
  end;
  FTarget := OpenFb(FOpt.Target, False, 0);
  if FPlan.HasSource then
    FSource := OpenFb(FOpt.Source, False, 0);
end;

procedure TBuild.Load;
var
  VFbSource, VSeedSource, VFrom: IRegenRowSource;
  VSink: IRegenRowSink;
  VTable: TRgBuildTable;
begin
  if FOpt.ViaModules then
  begin
    LoadViaModules;
    Exit;
  end;
  VSink := TFbRowSink.Create(FTarget);
  if Assigned(FOpt.WrapSink) then
    VSink := FOpt.WrapSink(VSink);
  if FSource <> nil then
    VFbSource := TFbRowSource.Create(FSource);
  if FOpt.SeedDir <> '' then
    VSeedSource := TCsvRowSource.Create(FOpt.SeedDir);
  if VFbSource <> nil then
    VFbSource.BeginLoad;
  try
    for var VLoad in FPlan.Loads do
    begin
      if VLoad.From = RG_FROM_EMPTY then
        Continue;
      FStep := 'load ' + VLoad.Table;
      VFrom := if VLoad.From = RG_FROM_SEED then VSeedSource else VFbSource;
      if VFrom = nil then
        raise ERgBuildError.CreateFmt('no row source for %s (from %s)', [VLoad.Table, VLoad.From]);
      VTable.Table := VLoad.Table;
      VTable.From := VLoad.From;
      VTable.PlanRows := VLoad.ExpectedRows;
      VTable.Written := PumpTable(VFrom, VSink, VLoad, FOpt.BatchRows, VTable.SourceRows);
      FResult.Tables := FResult.Tables + [VTable];
      Journal('LOAD', Format('%s from %s: %d row(s) written, %d in the source snapshot, %d at plan time', [VLoad.Table,
        VLoad.From, VTable.Written, VTable.SourceRows, VTable.PlanRows]));
      if VTable.Written <> VTable.SourceRows then
        raise ERgBuildError.CreateFmt('%s: %d row(s) written, the source holds %d', [VLoad.Table, VTable.Written,
          VTable.SourceRows]);
    end;
  finally
    if VFbSource <> nil then
      VFbSource.EndLoad;
  end;
end;

{ spec step 6: every sequence takes the source's current value (SET GENERATOR is exact on Firebird 4) }
procedure TBuild.SetSequences;
var
  VSet: Integer;
begin
  FStep := '60-generators';
  VSet := 0;
  for var VRow in Column(FTarget, SQL_USER_SEQUENCES) do
  begin
    var VName := VRow[0];
    if (FSource = nil) or (Scalar(FSource, 'SELECT COUNT(*) FROM RDB$GENERATORS WHERE RDB$GENERATOR_NAME = ' +
      SqlLiteral(VName)) = 0) then
      Continue;
    var VValue: Int64 := Scalar(FSource, 'SELECT GEN_ID(' + QuoteName(VName) + ', 0) FROM RDB$DATABASE');
    FTarget.ExecSQL('SET GENERATOR ' + QuoteName(VName) + ' TO ' + IntToStr(VValue));  // dl:ok query-in-loop@fed1 -- REVIEWED 2026-12-02 v165 RG-B: DDL from the reviewed plan file, one statement at a time on purpose (spec step 5: a failure names its statement)
    var VNow: Int64 := Scalar(FTarget, 'SELECT GEN_ID(' + QuoteName(VName) + ', 0) FROM RDB$DATABASE');
    if VNow <> VValue then
      raise ERgBuildError.CreateFmt('sequence %s is %d after SET GENERATOR %d', [VName, VNow, VValue]);
    Inc(VSet);
  end;
  Journal('STEP', Format('60-generators: %d sequence(s) set to the source value', [VSet]));
end;

{ identity columns: the target's internal generator takes the source's current value; RESTART WITH is read back and
  corrected once, so the result does not depend on how this server counts the restart value }
procedure TBuild.SetIdentities;
var
  VSet: Integer;
  VTargetGen: TDictionary<string, string>;
begin
  FStep := '60-generators identity';
  VSet := 0;
  if FSource = nil then
    Exit;
  VTargetGen := TDictionary<string, string>.Create;
  try
    for var VRow in Column(FTarget, SQL_IDENTITIES) do
      VTargetGen.AddOrSetValue(VRow[0] + '.' + VRow[1], VRow[2]);
    for var VRow in Column(FSource, SQL_IDENTITIES) do
    begin
      var VGen: string;
      if not VTargetGen.TryGetValue(VRow[0] + '.' + VRow[1], VGen) then
        Continue;
      var VWant: Int64 := Scalar(FSource, 'SELECT GEN_ID(' + QuoteName(VRow[2]) + ', 0) FROM RDB$DATABASE');
      var VRestart := VWant;
      for var VTry := 1 to 2 do
      begin
        FTarget.ExecSQL(Format('ALTER TABLE %s ALTER COLUMN %s RESTART WITH %d', [QuoteName(VRow[0]), QuoteName(VRow[1]),
          VRestart]));
        var VNow: Int64 := Scalar(FTarget, 'SELECT GEN_ID(' + QuoteName(VGen) + ', 0) FROM RDB$DATABASE');
        if VNow = VWant then
          Break;
        if VTry = 2 then
          raise ERgBuildError.CreateFmt('identity %s.%s is %d, the source %d', [VRow[0], VRow[1], VNow, VWant]);
        VRestart := VRestart + (VWant - VNow);
      end;
      Inc(VSet);
    end;
  finally
    VTargetGen.Free;
  end;
  Journal('STEP', Format('60-generators: %d identity column(s) set to the source value', [VSet]));
end;

{ a generator the source cannot feed (no --source, a module-fed load, or a source without it) is left at its start by
  SetSequences; here it moves to max(key column) of the DL_FIELDS_INFO row naming it, never lowered, so the next
  GEN_ID does not collide with a loaded row }
procedure TBuild.SetSequencesFromData;
var
  VSet: Integer;
begin
  FStep := '60-generators data';
  VSet := 0;
  if Scalar(FTarget, SQL_HAS_FIELDS_INFO) > 0 then
    for var VRow in Column(FTarget, SQL_FIELDS_SEQUENCES) do
    begin
      if Assigned(FSource) and (Scalar(FSource, 'SELECT COUNT(*) FROM RDB$GENERATORS WHERE TRIM(RDB$GENERATOR_NAME) = ' +
        SqlLiteral(VRow[2])) > 0) then
        Continue;
      var VMax: Int64 := Scalar(FTarget, 'SELECT COALESCE(MAX(' + QuoteName(VRow[1]) + '), 0) FROM ' + QuoteName(VRow[0]));
      var VNow: Int64 := Scalar(FTarget, 'SELECT GEN_ID(' + QuoteName(VRow[2]) + ', 0) FROM RDB$DATABASE');
      if VMax <= VNow then
        Continue;
      FTarget.ExecSQL('SET GENERATOR ' + QuoteName(VRow[2]) + ' TO ' + IntToStr(VMax));  // dl:ok query-in-loop@33d2 -- REVIEWED 2026-12-22 FIELDIMPTAIL24B: DDL, one statement at a time so a failure names its generator
      Inc(VSet);
    end;
  Journal('STEP', Format('60-generators: %d sequence(s) raised to max(key column)', [VSet]));
end;

procedure TBuild.SetStatistics;
var
  VCount: Integer;
begin
  FStep := 'statistics';
  VCount := 0;
  for var VRow in Column(FTarget, SQL_USER_INDICES) do
  begin
    FTarget.ExecSQL('SET STATISTICS INDEX ' + QuoteName(VRow[0]));  // dl:ok query-in-loop@10f4 -- REVIEWED 2026-12-02 v165 RG-B: one ALTER COLUMN RESTART per identity column: Firebird has no set-based form
    Inc(VCount);
  end;
  Journal('STEP', Format('statistics: %d index(es)', [VCount]));
end;

function TBuild.Run: TRgBuildResult;  // dl:ok too-many-exit-points@0028 -- REVIEWED 2026-12-03 REVFIX-165: guard clauses, each refusal / failure journals and exits with its own code; one more for a verify that raises after BUILT
var
  VReason: string;
  VWatch: TStopwatch;
begin
  try
    VReason := Refusal;
    if VReason = '' then
      ReadSource;
  except
    on E: Exception do
      if (E is ERgBuildError) or (E is EFbConnStringError) or (E is ERgPlanError) then
        VReason := E.Message
      else
        raise;
  end;
  if VReason <> '' then
  begin
    Say('regen-build refused: ' + VReason);
    FResult.Failed := VReason;
    FResult.ExitCode := EXIT_REFUSED;
    Exit(FResult);
  end;
  if not FOpt.Apply then
  begin
    DryRun;
    Exit(FResult);
  end;
  if (FSourceFile <> '') and TFile.Exists(FSourceFile) and (DiskFree(Ord(UpCase(FTargetFile[1])) - Ord('A') + 1)
    < SPACE_FACTOR * TFile.GetSize(FSourceFile)) then
  begin
    FResult.Failed := 'not enough free space for the target (needs twice the source size)';
    Say('regen-build refused: ' + FResult.Failed);
    FResult.ExitCode := EXIT_REFUSED;
    Exit(FResult);
  end;
  FJournal := TPath.Combine(FPlan.Dir, RG_FILE_JOURNAL);
  VWatch := TStopwatch.StartNew;
  Journal('START', Format('plan=%s source=%s target=%s', [FPlan.Hash, FPlan.SourceName, FTargetFile]));
  try
    WriteDropped;
    CreateTarget;
    RunFileInOneTx(F_DOMAINS);
    RunFileInOneTx(F_TABLES);
    RunFileInOneTx(F_SEQUENCES);
    Load;
    if PlanStatements(FPlan, RG_FILE_NONE) <> nil then
      RunFileInOneTx(RG_FILE_NONE);
    for var VName in F_POST_LOAD do
      RunFileEach(VName);
    SetSequences;
    SetIdentities;
    SetSequencesFromData;
    { procedural objects under the charset their source was compiled with (SQL_PSQL_CHARSET) }
    FreeAndNil(FTarget);
    FTarget := OpenFb(FOpt.Target, False, 0, if FPsqlCharset = '' then CHARSET_UTF8 else FPsqlCharset);
    Journal('PSQL', 'compiled under character set ' + (if FPsqlCharset = '' then CHARSET_UTF8 else FPsqlCharset));
    for var VName in F_LAST do
      RunFileEach(VName);
    SetStatistics;
    FStep := 'marker';
    FTarget.ExecSQL('COMMENT ON DATABASE IS ' + (if FDescription = '' then 'NULL' else SqlLiteral(FDescription)));
    FreeAndNil(FTarget);
    Journal(RG_J_BUILT, Format('target=%s in %d s', [FTargetFile, VWatch.ElapsedMilliseconds div MSecsPerSec]));
  except
    on E: Exception do
    begin
      FResult.Failed := FStep + ': ' + E.Message;
      Journal(RG_J_FAILED, FResult.Failed + (if FResult.Created then ' -- the target is INCOMPLETE; remove it with repo regen-build --discard' else ' -- no target was created'));
      FResult.ExitCode := EXIT_REFUSED;
      Exit(FResult);
    end;
  end;
  if not FPlan.HasSource then
  begin
    Journal(RG_J_VERIFIED, 'skipped: the plan has no source to verify against (seeds only)');
    Exit(FResult);
  end;
  FreeAndNil(FSource);
  try
    FResult.Verify := RunRegenVerify(FPlan.Dir, FOpt.Source, FOpt.Target);
  except
    on E: Exception do
    begin
      { REVFIX-165: a verify that raises after BUILT must still end in a journal line and a refusal exit, not a FATAL 3 }
      FResult.Failed := 'regen-verify: ' + E.Message;
      Journal(RG_J_FAILED, FResult.Failed + ' -- do not swap; remove the target with --discard');
      FResult.ExitCode := EXIT_REFUSED;
      Exit(FResult);
    end;
  end;
  FResult.Verified := True;
  for var VItem in FResult.Verify.Items do
    Say('  ' + VerifyItemText(VItem));
  if Length(FResult.Verify.Items) = 0 then
    Journal(RG_J_VERIFIED, Format('0 findings, %d table(s) compared', [FResult.Verify.TablesCompared]))
  else
  begin
    FResult.Failed := Format('regen-verify: %d finding(s)', [Length(FResult.Verify.Items)]);
    Journal(RG_J_FAILED, FResult.Failed + ' -- do not swap; remove the target with --discard');
    FResult.ExitCode := EXIT_DIFF;
  end;
  Result := FResult;
end;

function RunRegenBuild(const pOptions: TRgBuildOptions; const pLog: TProc<string>): TRgBuildResult;
var
  VBuild: TBuild;
begin
  VBuild := TBuild.Create(pOptions, pLog);
  try
    Result := VBuild.Run;
  finally
    VBuild.Free;
  end;
end;

function DiscardRegenTarget(const pPlanDir, pTarget: string): string;
var
  VHash, VJournal, VReason, VText: string;
begin
  CheckPlanDir(ExpandFileName(pPlanDir), VHash);
  VJournal := TPath.Combine(ExpandFileName(pPlanDir), RG_FILE_JOURNAL);
  VReason := TargetRefusal(pTarget, '');
  if VReason <> '' then
    raise ERgBuildError.Create(VReason);
  Result := ExpandFileName(ConnDatabase(pTarget));
  VText := if TFile.Exists(VJournal) then TEncoding.UTF8.GetString(TFile.ReadAllBytes(VJournal)) else '';
  if (VHash <> '') and (OldJournalText(Result) <> Result) and not JournalOwnsTarget(VText, Result, VHash) and
    JournalOwnsTarget(VText, OldJournalText(Result), VHash) then
    raise ERgBuildError.CreateFmt('the journal of %s was written by drag-lint 2.9 or older, which put a question mark for each letter ' +
      'outside ASCII: it names %s, and that this is %s cannot be proved: not deleted -- when it is the failed target, delete the file by hand',
      [pPlanDir, OldJournalText(Result), Result]);
  if (VHash = '') or not JournalOwnsTarget(VText, Result, VHash) then
    raise ERgBuildError.CreateFmt('the journal of %s does not mark %s as an unfinished or failed target this plan created (a built and verified target is a live database): not deleted', [pPlanDir, Result]);
  if not TFile.Exists(Result) then
    raise ERgBuildError.CreateFmt('%s does not exist: nothing to discard', [Result]);
  TFile.Delete(Result);
  AddJournalLine(VJournal, JournalLine(Now, RG_J_DISCARDED, Format('target=%s plan=%s', [Result, VHash])));
end;

end.
