unit DRagLint.FieldRepo.Migrate;

{ drag-lint 1.53 -- lane FR-MODEL, 1.54 -- lane EVCOLS, 1.55 -- lane XTABLE, 1.56 -- lane GC-S: `repo migrate`, a repository
  file of schema 1, 2, 3 or 4 to the current schema 5 (design 2026-11-22-field-repository-v2-design.md section 4.7, rulings
  2026-11-23 R2 / R5 / R6; schema 4: 2026-11-26-cross-table-fields-design.md 2.3; schema 5: plan 2026-11-27-v156-plan.md
  GRIDCOL2 and 2026-11-27-derived-field-lineage-design.md section 3).
  1.71 -- lane LOOKUPCACHE: schema 12 makes one column longer: its table is copied into a new one of the same name.
  2.9 -- lane FEV29-A: schema 13 adds DL_EVENT_SIDES; its rows are derived from the stored events.
  2.9 -- lane FEV29-C: schema 14 adds DL_DATASET_EVENTS, empty: `repo read-dfm` fills it.
  2.15 -- lane SCHEMA315: schema 15 adds DL_FIELDS_INFO.LONG_LABEL and SENSITIVE, empty; the row counts are compared before the
  commit; UndoMigration goes back to 14.
  No table, column or value is dropped or renamed; event code of layout type Field moves into the event columns. }

interface

type
  /// <summary>What a migration did (or, for a dry run, would do).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.Migrate.pas) ?, DRagLint.CLI.RepoModel.RunMigrate (DRagLint.CLI.RepoModel.pas) ?, DRagLint.FieldRepo.Migrate.MigrateRepository (DRagLint.FieldRepo.Migrate.pas), DRagLint.FieldRepo.Migrate.PlanText (DRagLint.FieldRepo.Migrate.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI.RepoModel, DRagLint.FieldRepo.Migrate</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrMigrateResult = record
    /// <summary>True when the file was at the current schema already; nothing else is set then.</summary>
    AlreadyCurrent: Boolean;
    /// <summary>ISCALCULATED rows whose FIELD_KIND is NULL or 1; they get FIELD_KIND 2. Schema 1 only, else 0.</summary>
    CalcRows: Integer;
    /// <summary>Rows with ALIGNMENT -2 (TableTools: not set); they get NULL.</summary>
    AlignmentRows: Integer;
    /// <summary>DL_LAYOUT_EVENTS rows of layout type Field that move into the event columns.</summary>
    EventRows: Integer;
    /// <summary>Events with stored code that get a DL_EVENT_SIDES row (schema 13), by the rule of
    /// DRagLint.FieldRepo.EventSide.</summary>
    EventSideRows: Integer;
    /// <summary>True when the change was written (apply), False for a dry run.</summary>
    Applied: Boolean;
    /// <summary>The before-migrate backup file written by an apply; '' otherwise.</summary>
    BackupFile: string;
    /// <summary>The plan line of the dry run (also set after an apply).</summary>
    Plan: string;
    /// <summary>Tables the file had before, and the rows in them (without DL_META); an apply that leaves other counts is rolled
    /// back.</summary>
    KeptTables, KeptRows: Integer;
    /// <summary>UndoMigration only: fields with a LONG_LABEL and fields with a SENSITIVE mark; the older schema has no place for
    /// them, they stay in the backup file only.</summary>
    LongLabels, SensitiveFields: Integer;
    /// <summary>UndoMigration only: the schema of the file, when there is nothing to undo; 0 otherwise.</summary>
    NothingToUndo: Integer;
  end;

/// <summary>Plans or applies the migration of a repository file to REPO_SCHEMA_VERSION.</summary>
/// <param name="pFileName">Repository file.</param>
/// <param name="pApply">False = dry run (the file is opened read-only and not a byte changes); True = write.</param>
/// <returns>The result; Plan reads `v6 -> v7: add DL_FIELDS_INFO.LOOKUP_DATASET, LOOKUP_CACHE, FIELD_PROPS, add
/// DL_GRID_COLUMNS.CONTAINER_NAME, ROW_INDEX, COL_INDEX, LAYOUT, create DL_GRID_CONTAINERS, ALIGNMENT -2 to NULL in N rows,
/// user_version 7`; from schema 5 the two adds start with UNBOUND_KIND and VIEW_CLASS, CAPTION, WIDTH, EVENT_NAMES (and
/// the CREATE list grows as below); from schema 4 the two adds start with NOTES, DERIVED_KIND
/// and PROPERTIES_CLASS_NAME, PROPERTIES; from schema 3 also `create DL_RELATIONS, DL_RELATION_COLUMNS,
/// DL_FIELD_INPUTS`; from schema 2 also the event columns, `create DL_GRID_COLUMNS, ...` (a table the old schema lacks is
/// created whole, never altered) and `move N Field events into columns`; from schema 1 also the schema-2 tables and
/// columns and FIELD_KIND 2; to schema 12 `widen DL_FIELDS_INFO.DESTTABLE 35 to 68`; to schema 13 `derive the side of N events` when an event has code. One `add` per table that gets columns, in table order; `create` is left out when no table
/// is new.</returns>
/// <exception cref="ERepoError">The file is missing.</exception>
/// <exception cref="ERepoSchemaError">The file is not a repository of a known schema.</exception>
/// <remarks>
/// An apply first writes `&lt;repo&gt;.before-migrate-&lt;yyyymmdd-hhnnss&gt;.txt` (the text backup in the file's old
/// schema), then runs ONE transaction: the copy of a table with a longer column, every ALTER TABLE ADD COLUMN and CREATE
/// TABLE, the row updates, user_version and
/// DL_META schema_version; a failure rolls everything back. A Field event whose field row does not exist, or whose event
/// has no column, stays in DL_LAYOUT_EVENTS (`repo check` reports it).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoModel.RunMigrate (DRagLint.CLI.RepoModel.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.EventSide.DeriveEventSides, DRagLint.FieldRepo.Migrate.ApplyMigration, DRagLint.FieldRepo.Migrate.PlanText, DRagLint.FieldRepo.Schema.CountRepoRowChanges, DRagLint.FieldRepo.Schema.OpenRepository, DRagLint.FieldRepo.Schema.RepoSchemaVersion, DRagLint.FieldRepo.TextBackup.BackupRepository, System.SysUtils.FormatDateTime/2, System.SysUtils.Now</para>
/// <para>Returns: Default(TFrMigrateResult)</para>
/// <seealso cref="DRagLint.FieldRepo.EventSide.DeriveEventSides"/>
/// <seealso cref="DRagLint.FieldRepo.Migrate.ApplyMigration"/>
/// <seealso cref="DRagLint.FieldRepo.Migrate.PlanText"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.CountRepoRowChanges"/>
/// <seealso cref="DRagLint.FieldRepo.Schema.OpenRepository"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function MigrateRepository(const pFileName: string; pApply: Boolean): TFrMigrateResult;

/// <summary>Plans or applies the way back from schema 15 to schema 14, for an older drag-lint.</summary>
/// <param name="pFileName">Repository file.</param>
/// <param name="pApply">False = dry run (the file is opened read-only); True = write.</param>
/// <returns>The result; NothingToUndo holds the schema of a file that is not schema 15. LongLabels and SensitiveFields count
/// what the older schema cannot hold.</returns>
/// <exception cref="ERepoError">The file is missing, or a row count changed (rolled back).</exception>
/// <exception cref="ERepoSchemaError">The file is not a repository of a known schema.</exception>
/// <remarks>An apply first writes `&lt;repo&gt;.before-undo-&lt;yyyymmdd-hhnnss&gt;.txt`, the text backup in schema 15, then drops
/// the two columns in ONE transaction. Every other value stays, also one entered after the migration. A file that came from
/// a schema before 14 ends at 14; its before-migrate backup holds the older one.</remarks>
function UndoMigration(const pFileName: string; pApply: Boolean): TFrMigrateResult;

implementation

uses
  DRagLint.Sql.WideBind,
  System.SysUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.EventSide,
  DRagLint.FieldRepo.TextBackup;

const
  KIND_VERSION = 2; // the schema that introduced FIELD_KIND 2 for ISCALCULATED rows
  EVENTS_VERSION = 3; // the schema whose event columns took the Field events of DL_LAYOUT_EVENTS

{ New columns and tables are derived from the two table sets, so one that a lane adds to a schema migrates with no edit
  here. }
function FindTable(const pTables: TArray<TRepoTable>; const pName: string; out pTable: TRepoTable): Boolean;
var
  VTable: TRepoTable;
begin
  for VTable in pTables do
    if SameText(VTable.Name, pName) then
    begin
      pTable := VTable;
      Exit(True);
    end;
  pTable := Default(TRepoTable);
  Result := False;
end;

{ The tables schema pFrom already has that get columns: each with ONLY the columns the current schema adds, in the
  table order of the current schema. }
function AlteredTables(pFrom: Integer): TArray<TRepoTable>;
var
  VCol, VOldCol: TRepoColumn;
  VNew, VOld, VAdd: TRepoTable;
  VOldTables: TArray<TRepoTable>;
begin
  Result := nil;
  VOldTables := RepoTablesFor(pFrom);
  for VNew in RepoTablesFor(REPO_SCHEMA_VERSION) do
  begin
    if not FindTable(VOldTables, VNew.Name, VOld) then
      Continue;
    VAdd := VNew;
    VAdd.Columns := nil;
    for VCol in VNew.Columns do
      if not VOld.FindColumn(VCol.Name, VOldCol) then
        VAdd.Columns := VAdd.Columns + [VCol];
    if VAdd.Columns <> nil then
      Result := Result + [VAdd];
  end;
end;

{ The text columns that schema pFrom has too, but shorter (schema 12: DL_FIELDS_INFO.DESTTABLE 35 -> 68): a table with
  only those columns, in the table order of the current schema. }
function WidenedTables(pFrom: Integer): TArray<TRepoTable>;
var
  VCol, VOldCol: TRepoColumn;
  VNew, VOld, VWide: TRepoTable;
begin
  Result := nil;
  for VNew in RepoTablesFor(REPO_SCHEMA_VERSION) do
  begin
    if not FindTable(RepoTablesFor(pFrom), VNew.Name, VOld) then
      Continue;
    VWide := VNew;
    VWide.Columns := nil;
    for VCol in VNew.Columns do
      if VOld.FindColumn(VCol.Name, VOldCol) and (VCol.MaxLen > VOldCol.MaxLen) then
        VWide.Columns := VWide.Columns + [VCol];
    if VWide.Columns <> nil then
      Result := Result + [VWide];
  end;
end;

{ The SQL of the indexes and triggers somebody put on a table. }
function TableExtras(pConn: TFDConnection; const pName: string): TArray<string>;
const
  SQL_EXTRAS = 'SELECT "sql" FROM sqlite_master WHERE "tbl_name" = :T AND "type" IN (''index'', ''trigger'') AND "sql" IS NOT NULL';
var
  VQuery: TFDQuery;
begin
  Result := nil;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pConn;
    OpenWide(VQuery, SQL_EXTRAS, [pName]);
    while not VQuery.Eof do
    begin
      Result := Result + [VQuery.Fields[0].AsString];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

{ SQLite cannot change the width of a column (its CHECK is part of the table): the rows go into a new table of the same
  name with the wider column. Every column of schema pFrom is copied; the new ones take their defaults.
  Indexes and triggers of the table are made again. }
procedure WidenTable(pConn: TFDConnection; pFrom: Integer; const pName: string);
const
  OLD_SUFFIX = '_OLD';
var
  VNew, VOld: TRepoTable;
  VCol: TRepoColumn;
  VNames: TArray<string>;
  VList, VOldName, VSql: string;
  VExtras: TArray<string>;
begin
  VExtras := TableExtras(pConn, pName);
  FindTable(RepoTablesFor(REPO_SCHEMA_VERSION), pName, VNew);
  FindTable(RepoTablesFor(pFrom), pName, VOld);
  VNames := nil;
  for VCol in VOld.Columns do
    VNames := VNames + [QuoteRepoIdent(VCol.Name)];
  VList := string.Join(', ', VNames);
  VOldName := QuoteRepoIdent(pName + OLD_SUFFIX);
  pConn.ExecSQL('ALTER TABLE ' + QuoteRepoIdent(pName) + ' RENAME TO ' + VOldName);
  pConn.ExecSQL(RepoTableDdl(VNew));
  pConn.ExecSQL('INSERT INTO ' + QuoteRepoIdent(pName) + ' (' + VList + ') SELECT ' + VList + ' FROM ' + VOldName + ' ORDER BY rowid');
  pConn.ExecSQL('DROP TABLE ' + VOldName);
  for VSql in VExtras do
    pConn.ExecSQL(VSql);  // dl:ok taint-sql-injection@88fb -- REVIEWED 2026-12-20 LOOKUPCACHE: the CREATE INDEX / CREATE TRIGGER text sqlite_master of the same file holds, run again as it was; the command line gives only the file name
end;

function NewTables(pFrom: Integer): TArray<TRepoTable>;
var
  VTable, VOld: TRepoTable;
begin
  Result := nil;
  for VTable in RepoTablesFor(REPO_SCHEMA_VERSION) do
    if not FindTable(RepoTablesFor(pFrom), VTable.Name, VOld) then
      Result := Result + [VTable];
end;

{ The row counts of the tables of schema pVersion, in table order. }
function RowCounts(pConn: TFDConnection; pVersion: Integer): TArray<Integer>;
var
  VTable: TRepoTable;
begin
  Result := nil;
  for VTable in RepoTablesFor(pVersion) do
    Result := Result + [RepoRowCount(pConn, VTable.Name)];
end;

{ Raises unless every table of schema pVersion still has pBefore rows. pMoved = Field events that went into columns. DL_META is
  not compared: it gets the version. }
procedure CheckRowCounts(pConn: TFDConnection; pVersion: Integer; const pBefore: TArray<Integer>; pMoved: Integer);
var
  VI, VWant, VNow: Integer;
  VTables: TArray<TRepoTable>;
begin
  VTables := RepoTablesFor(pVersion);
  for VI := 0 to High(VTables) do
  begin
    if VTables[VI].Name = REPO_META_TABLE then
      Continue;
    VWant := pBefore[VI] - (if VTables[VI].Name = REPO_TABLE_LAYOUT_EVENTS then pMoved else 0);
    VNow := RepoRowCount(pConn, VTables[VI].Name);
    if VNow <> VWant then
      raise ERepoError.CreateFmt('%s has %d rows instead of %d: nothing was changed', [VTables[VI].Name, VNow, VWant]);
  end;
end;

procedure CountKept(const pCounts: TArray<Integer>; pVersion: Integer; var pResult: TFrMigrateResult);
var
  VI: Integer;
  VTables: TArray<TRepoTable>;
begin
  VTables := RepoTablesFor(pVersion);
  pResult.KeptTables := Length(VTables) - 1;
  pResult.KeptRows := 0;
  for VI := 0 to High(VTables) do
    if VTables[VI].Name <> REPO_META_TABLE then
      Inc(pResult.KeptRows, pCounts[VI]);
end;

procedure ApplyMigration(pConn: TFDConnection; pFrom, pMoved: Integer);
var
  VTable, VWide: TRepoTable;
  VCol: TRepoColumn;
  VBefore: TArray<Integer>;
begin
  pConn.StartTransaction;
  try
    VBefore := RowCounts(pConn, pFrom);
    for VTable in WidenedTables(pFrom) do
      WidenTable(pConn, pFrom, VTable.Name); // has the added columns too
    for VTable in AlteredTables(pFrom) do
      if not FindTable(WidenedTables(pFrom), VTable.Name, VWide) then
        for VCol in VTable.Columns do
          pConn.ExecSQL('ALTER TABLE ' + QuoteRepoIdent(VTable.Name) + ' ADD COLUMN ' + ColumnDdl(VCol, False));
    for VTable in NewTables(pFrom) do
      pConn.ExecSQL(RepoTableDdl(VTable));
    MigrateRepoRows(pConn, pFrom);
    pConn.ExecSQL('PRAGMA user_version = ' + IntToStr(REPO_SCHEMA_VERSION));
    if pFrom < REPO_SCHEMA_VERSION_EVENT_SIDES then // a file that has the table keeps its rows as they are
      StoreEventSides(pConn, DeriveEventSides(pConn)); // needs the table, the moved Field events and the new user_version
    CheckRowCounts(pConn, pFrom, VBefore, pMoved);
    pConn.Commit;
  except
    pConn.Rollback;
    raise;
  end;
end;

function PlanText(pFrom: Integer; const pResult: TFrMigrateResult): string;
var
  VCol, VOldCol: TRepoColumn;
  VTable, VOld: TRepoTable;
  VColumns, VTables: TArray<string>;
begin
  Result := Format('v%d -> v%d: ', [pFrom, REPO_SCHEMA_VERSION]);
  for VTable in AlteredTables(pFrom) do
  begin
    VColumns := nil;
    for VCol in VTable.Columns do
      VColumns := VColumns + [VCol.Name];
    Result := Result + Format('add %s.%s, ', [VTable.Name, string.Join(', ', VColumns)]);  // dl:ok concat-in-loop@00a4 -- REVIEWED 2026-11-26 GC-S: one piece per altered table (two in schema 5); a TStringBuilder adds nothing
  end;
  for VTable in WidenedTables(pFrom) do
    for VCol in VTable.Columns do
      if FindTable(RepoTablesFor(pFrom), VTable.Name, VOld) and VOld.FindColumn(VCol.Name, VOldCol) then
        Result := Result + Format('widen %s.%s %d to %d, ', [VTable.Name, VCol.Name, VOldCol.MaxLen, VCol.MaxLen]);  // dl:ok concat-in-loop@6933 -- REVIEWED 2026-12-20 LOOKUPCACHE: one piece per widened column (one in schema 12)
  VTables := nil;
  for VTable in NewTables(pFrom) do
    VTables := VTables + [VTable.Name];
  if VTables <> nil then
    Result := Result + Format('create %s, ', [string.Join(', ', VTables)]);
  if pFrom < KIND_VERSION then
    Result := Result + Format('FIELD_KIND 2 for %d ISCALCULATED rows, ', [pResult.CalcRows]);
  Result := Result + Format('ALIGNMENT -2 to NULL in %d rows, ', [pResult.AlignmentRows]);
  if (pFrom >= KIND_VERSION) and (pFrom < EVENTS_VERSION) then
    Result := Result + Format('move %d Field events into columns, ', [pResult.EventRows]);
  if pResult.EventSideRows > 0 then
    Result := Result + Format('derive the side of %d events, ', [pResult.EventSideRows]);
  Result := Result + Format('user_version %d', [REPO_SCHEMA_VERSION]);
end;

function MigrateRepository(const pFileName: string; pApply: Boolean): TFrMigrateResult;
var
  VConn: TFDConnection;
  VFrom: Integer;
  VRows: TRepoRowChanges;
begin
  Result := Default(TFrMigrateResult);
  VConn := OpenRepository(pFileName, not pApply);
  try
    VFrom := RepoSchemaVersion(VConn);
    if VFrom >= REPO_SCHEMA_VERSION then
    begin
      Result.AlreadyCurrent := True;
      Exit;
    end;
    VRows := CountRepoRowChanges(VConn, VFrom);
    Result.CalcRows := VRows.CalcRows;
    Result.AlignmentRows := VRows.AlignmentRows;
    Result.EventRows := VRows.EventRows;
    if VFrom < REPO_SCHEMA_VERSION_EVENT_SIDES then
      Result.EventSideRows := Length(DeriveEventSides(VConn));
    Result.Plan := PlanText(VFrom, Result);
    CountKept(RowCounts(VConn, VFrom), VFrom, Result);
    if not pApply then
      Exit;
    Result.BackupFile := pFileName + '.before-migrate-' + FormatDateTime('yyyymmdd-hhnnss', Now) + '.txt';
    BackupRepository(VConn, Result.BackupFile);
    ApplyMigration(VConn, VFrom, VRows.EventRows);
    Result.Applied := True;
  finally
    VConn.Free;
  end;
end;

{ Drops what schema 15 added: columns only. An index or trigger somebody made on one of them stops it, and nothing changes. }
procedure ApplyUndo(pConn: TFDConnection; pTo: Integer);
var
  VBefore: TArray<Integer>;
  VTable: TRepoTable;
  VCol: TRepoColumn;
begin
  pConn.StartTransaction;
  try
    VBefore := RowCounts(pConn, pTo);
    for VTable in AlteredTables(pTo) do
      for VCol in VTable.Columns do
        pConn.ExecSQL('ALTER TABLE ' + QuoteRepoIdent(VTable.Name) + ' DROP COLUMN ' + QuoteRepoIdent(VCol.Name));
    pConn.ExecSQL('PRAGMA user_version = ' + IntToStr(pTo));
    SetRepoMeta(pConn, REPO_META_SCHEMA_VERSION, IntToStr(pTo));
    CheckRowCounts(pConn, pTo, VBefore, 0);
    pConn.Commit;
  except
    pConn.Rollback;
    raise;
  end;
end;

function UndoMigration(const pFileName: string; pApply: Boolean): TFrMigrateResult;
const
  TARGET = REPO_SCHEMA_VERSION_MARKS - 1;
  SQL_FILLED = 'SELECT COUNT(*) FROM "DL_FIELDS_INFO" WHERE COALESCE("%s", '''') <> ''''';
var
  VConn: TFDConnection;
  VFrom: Integer;
begin
  Result := Default(TFrMigrateResult);
  VConn := OpenRepository(pFileName, not pApply);
  try
    VFrom := RepoSchemaVersion(VConn);
    if VFrom <> REPO_SCHEMA_VERSION_MARKS then
    begin
      Result.NothingToUndo := VFrom;
      Exit;
    end;
    Result.LongLabels := VConn.ExecSQLScalar(Format(SQL_FILLED, [REPO_COL_LONG_LABEL]));
    Result.SensitiveFields := VConn.ExecSQLScalar(Format(SQL_FILLED, [REPO_COL_SENSITIVE]));
    CountKept(RowCounts(VConn, TARGET), TARGET, Result);
    Result.Plan := Format('v%d -> v%d: drop DL_FIELDS_INFO.%s (%d filled), %s (%d filled), user_version %1:d', [VFrom, TARGET,
      REPO_COL_LONG_LABEL, Result.LongLabels, REPO_COL_SENSITIVE, Result.SensitiveFields]);
    if not pApply then
      Exit;
    Result.BackupFile := pFileName + '.before-undo-' + FormatDateTime('yyyymmdd-hhnnss', Now) + '.txt';
    BackupRepository(VConn, Result.BackupFile);
    ApplyUndo(VConn, TARGET);
    Result.Applied := True;
  finally
    VConn.Free;
  end;
end;

end.
