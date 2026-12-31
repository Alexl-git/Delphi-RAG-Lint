program RegenSchemaTests;

{$APPTYPE CONSOLE}

{ drag-lint 1.63 lane RG-MODEL -- console tests for contract C3, repository schema 8 (PLAN-163 G1 + N1 + addendum E2a;
  REGEN spec 2.1 read with the 7 -> 8 erratum of PLAN-163 0.3). Commit 1 pinned the TABLE SET of schema 8 (columns
  appended to existing tables, four new tables, their keys); RG-MODEL.1 makes 8 current: migration 7 -> 8, #DLREPO 8.
  Names are spelled out as strings on purpose: the file compiles against a schema-7 build too and FAILS there (RED).

  Output: one PASS / FAIL line per check, then "SUMMARY pass=N fail=M". Exit code 0 only when fail=0. }

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.Variants,
  FireDAC.Stan.Intf,
  FireDAC.Stan.Option,
  FireDAC.Stan.Error,
  FireDAC.UI.Intf,
  FireDAC.Phys.Intf,
  FireDAC.Stan.Def,
  FireDAC.Stan.Pool,
  FireDAC.Stan.Async,
  FireDAC.Phys,
  FireDAC.Phys.SQLite,
  FireDAC.Phys.SQLiteDef,
  FireDAC.Stan.ExprFuncs,
  FireDAC.ConsoleUI.Wait,
  FireDAC.Stan.Param,
  FireDAC.DatS,
  FireDAC.DApt.Intf,
  FireDAC.DApt,
  FireDAC.Comp.DataSet,
  FireDAC.Comp.Client,
  DRagLint.Core.DirWalk in '..\..\src\core\DRagLint.Core.DirWalk.pas',
  DRagLint.Sql.WideBind in '..\..\src\sql\DRagLint.Sql.WideBind.pas',
  DRagLint.FieldRepo.Schema in '..\..\src\sql\DRagLint.FieldRepo.Schema.pas',
  DRagLint.FieldRepo.Kinds in '..\..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.FieldRepo.TextBackup in '..\..\src\sql\DRagLint.FieldRepo.TextBackup.pas',
  DRagLint.FieldRepo.EventSide in '..\..\src\sql\DRagLint.FieldRepo.EventSide.pas',
  DRagLint.FieldRepo.Migrate in '..\..\src\sql\DRagLint.FieldRepo.Migrate.pas',
  DRagLint.Core.PageHint in '..\..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.RuleFiles in '..\..\src\core\DRagLint.Core.RuleFiles.pas',
  DRagLint.Core.FormText in '..\..\src\core\DRagLint.Core.FormText.pas';

const
  V7 = 7;
  V8 = 8;
  FIELDS_ADD = ',FIELD_POSITION,DEFAULT_SOURCE,COMPUTED_SOURCE,IDENTITY_TYPE,IDENTITY_START,IDENTITY_INCREMENT,' +
    'FIELD_PRECISION,CHARSET,COLLATION,DB_DESCRIPTION,FIB_VERSION';
  ENUM_ADD = ',ORDINAL,LEGACY_CODE,CAPTION,IS_FILLER';
  DOMAINS_ADD = ',COLLATION,DB_DESCRIPTION';
  CONSTRAINTS_ADD = ',CHECK_SOURCE,INDEX_NAME,INDEX_DESCENDING';
  GENERATORS_ADD = ',INITIAL_VALUE,INCREMENT_BY,DB_DESCRIPTION';
  NEW_TABLES = ',DL_TABLES_INFO,DL_INDICES,DL_INDEX_SEGMENTS,DL_ENUM_TYPES';
  TABLES_INFO_COLS = 'TABLE_NAME,RELATION_KIND,EXTERNAL_FILE,DB_DESCRIPTION,OWNER_NAME';
  INDICES_COLS = 'INDEX_NAME,TABLE_NAME,UNIQUE_FLAG,DESCENDING,EXPRESSION_SOURCE,INACTIVE,DB_DESCRIPTION';
  SEGMENTS_COLS = 'INDEX_NAME,POSITION,COLUMN_NAME';
  ENUM_TYPES_COLS = 'ENUMTYPE,DELPHI_TYPE,STORAGE_TYPE,BYTE_ENCODING,BYTE_OFFSET,VALID_MIN,VALID_MAX,UNDEFINED_VALUE,' +
    'OUT_OF_RANGE,FALLBACK_MEMBER,LEGACY_HELPER,DOCUMENTATION';

var
  GPass: Integer = 0;
  GFail: Integer = 0;
  GDir: string;

procedure Check(const pName: string; pCond: Boolean; const pDetail: string = '');
begin
  if pCond then
  begin
    Inc(GPass);
    Writeln('PASS ', pName);
  end
  else
  begin
    Inc(GFail);
    Writeln('FAIL ', pName, ' ', pDetail);
  end;
end;

function RaisedClass(pProc: TProc): string;
begin
  Result := '';
  try
    pProc;
  except
    on E: Exception do
      Result := E.ClassName;
  end;
end;

{ The table set of a version, or nil when the build does not know it (a schema-7 build raises for 8: RED, not a crash). }
function TablesOf(pVersion: Integer): TArray<TRepoTable>;
begin
  try
    Result := RepoTablesFor(pVersion);
  except
    on ERepoError do
      Result := nil;
  end;
end;

function ColumnNames(pVersion: Integer; const pTable: string): string;
var
  vTable: TRepoTable;
  vCol: TRepoColumn;
begin
  Result := '';
  for vTable in TablesOf(pVersion) do
    if vTable.Name = pTable then
      for vCol in vTable.Columns do
        Result := Result + IfThen(Result = '', '', ',') + vCol.Name;
end;

function PkNames(pVersion: Integer; const pTable: string): string;
var
  vTable: TRepoTable;
  vCol: TRepoColumn;
begin
  Result := '';
  for vTable in TablesOf(pVersion) do
    if vTable.Name = pTable then
      for vCol in vTable.PkColumns do
        Result := Result + IfThen(Result = '', '', ',') + vCol.Name;
end;

function TableNames(pVersion: Integer): string;
var
  vTable: TRepoTable;
begin
  Result := '';
  for vTable in TablesOf(pVersion) do
    Result := Result + IfThen(Result = '', '', ',') + vTable.Name;
end;

{ True when every column of schema 8 that schema 7 does not have in an EXISTING table is NULL-able with no default
  (SQLite ADD COLUMN cannot add NOT NULL without a default; NULL = "not captured yet"). }
function AppendedColumnsNullable(out pBad: string): Boolean;
var
  vTable: TRepoTable;
  vCol: TRepoColumn;
  vOld: string;
begin
  pBad := '';
  for vTable in TablesOf(V8) do
  begin
    vOld := ',' + ColumnNames(V7, vTable.Name) + ',';
    if vOld = ',,' then
      Continue;
    for vCol in vTable.Columns do
      if (not vOld.Contains(',' + vCol.Name + ',')) and (vCol.NotNull or (vCol.DefaultSql <> '') or (vCol.PkOrder > 0)) then
        pBad := pBad + ' ' + vTable.Name + '.' + vCol.Name;
  end;
  Result := (pBad = '') and (TablesOf(V8) <> nil);
end;

procedure TestShape;
var
  vBad: string;
begin
  Check('S1 schema 8 = the tables of schema 7, then DL_TABLES_INFO, DL_INDICES, DL_INDEX_SEGMENTS, DL_ENUM_TYPES',
    TableNames(V8) = TableNames(V7) + NEW_TABLES, TableNames(V8));
  Check('S2 DL_FIELDS_INFO 8 = 7 + the eleven column facts (last, in this order)',
    ColumnNames(V8, 'DL_FIELDS_INFO') = ColumnNames(V7, 'DL_FIELDS_INFO') + FIELDS_ADD, ColumnNames(V8, 'DL_FIELDS_INFO'));
  Check('S3 N1: DL_DATASETS_INFO 8 = 7 + FIB_VERSION',
    ColumnNames(V8, 'DL_DATASETS_INFO') = ColumnNames(V7, 'DL_DATASETS_INFO') + ',FIB_VERSION', ColumnNames(V8, 'DL_DATASETS_INFO'));
  Check('S4 N1: DL_ERROR_MESSAGES 8 = 7 + FIB_VERSION',
    ColumnNames(V8, 'DL_ERROR_MESSAGES') = ColumnNames(V7, 'DL_ERROR_MESSAGES') + ',FIB_VERSION',
    ColumnNames(V8, 'DL_ERROR_MESSAGES'));
  Check('S5 E2a: DL_ENUMVALUES 8 = 7 + ORDINAL, LEGACY_CODE, CAPTION, IS_FILLER',
    ColumnNames(V8, 'DL_ENUMVALUES') = ColumnNames(V7, 'DL_ENUMVALUES') + ENUM_ADD, ColumnNames(V8, 'DL_ENUMVALUES'));
  Check('S6 DL_DOMAINS 8 = 7 + COLLATION, DB_DESCRIPTION',
    ColumnNames(V8, 'DL_DOMAINS') = ColumnNames(V7, 'DL_DOMAINS') + DOMAINS_ADD, ColumnNames(V8, 'DL_DOMAINS'));
  Check('S7 DL_CONSTRAINTS 8 = 7 + CHECK_SOURCE, INDEX_NAME, INDEX_DESCENDING',
    ColumnNames(V8, 'DL_CONSTRAINTS') = ColumnNames(V7, 'DL_CONSTRAINTS') + CONSTRAINTS_ADD, ColumnNames(V8, 'DL_CONSTRAINTS'));
  Check('S8 DL_GENERATORS 8 = 7 + INITIAL_VALUE, INCREMENT_BY, DB_DESCRIPTION',
    ColumnNames(V8, 'DL_GENERATORS') = ColumnNames(V7, 'DL_GENERATORS') + GENERATORS_ADD, ColumnNames(V8, 'DL_GENERATORS'));
  Check('S9 DL_TABLES_INFO columns, key TABLE_NAME', (ColumnNames(V8, 'DL_TABLES_INFO') = TABLES_INFO_COLS) and
    (PkNames(V8, 'DL_TABLES_INFO') = 'TABLE_NAME'), ColumnNames(V8, 'DL_TABLES_INFO'));
  Check('S10 DL_INDICES columns, key INDEX_NAME', (ColumnNames(V8, 'DL_INDICES') = INDICES_COLS) and
    (PkNames(V8, 'DL_INDICES') = 'INDEX_NAME'), ColumnNames(V8, 'DL_INDICES'));
  Check('S11 DL_INDEX_SEGMENTS columns, key INDEX_NAME, POSITION', (ColumnNames(V8, 'DL_INDEX_SEGMENTS') = SEGMENTS_COLS) and
    (PkNames(V8, 'DL_INDEX_SEGMENTS') = 'INDEX_NAME,POSITION'), ColumnNames(V8, 'DL_INDEX_SEGMENTS'));
  Check('S12 E2a: DL_ENUM_TYPES columns, key ENUMTYPE', (ColumnNames(V8, 'DL_ENUM_TYPES') = ENUM_TYPES_COLS) and
    (PkNames(V8, 'DL_ENUM_TYPES') = 'ENUMTYPE'), ColumnNames(V8, 'DL_ENUM_TYPES'));
  Check('S13 every column appended to an existing table is NULL-able, no default, not a key', AppendedColumnsNullable(vBad), vBad);
  Check('S14 control: schema 7 is unchanged (no DL_TABLES_INFO, no FIB_VERSION, no ORDINAL)',
    (not TableNames(V7).Contains('DL_TABLES_INFO')) and (not ColumnNames(V7, 'DL_FIELDS_INFO').Contains('FIB_VERSION')) and
    (not ColumnNames(V7, 'DL_ENUMVALUES').Contains('ORDINAL')) and (ColumnNames(V7, 'DL_ENUMVALUES') <> ''));
  Check('S15 RepoTablesFor(16) raises (the range ends at 15, 2.15 SCHEMA315)', RaisedClass(procedure begin RepoTablesFor(REPO_SCHEMA_VERSION + 1); end) = 'ERepoError');
  Check('S16 RG-MODEL.1: schema 8 is followed by schema 9 (1.67 TT-1), then schemas 10 and 11 (1.69) and schema 12 (1.71), schemas 13 and 14 (2.9) and the current schema 15 (2.15)', (REPO_SCHEMA_VERSION_HOMES = V8 + 1) and (REPO_SCHEMA_VERSION = V8 + 7), IntToStr(REPO_SCHEMA_VERSION));
end;

function RawConnection(const pPath: string): TFDConnection;
begin
  Result := TFDConnection.Create(nil);
  Result.DriverName := 'SQLite';
  Result.Params.Values['Database'] := pPath;
  Result.LoginPrompt := False;
  Result.Connected := True;
end;

procedure TestCreate;
var
  vPath: string;
  vConn: TFDConnection;
begin
  vPath := TPath.Combine(GDir, 'v8.dlrepo');
  Check('C1 CreateRepository at schema 8 succeeds', RaisedClass(procedure begin CreateRepository(vPath, V8); end) = '');
  if not TFile.Exists(vPath) then
    Exit;
  vConn := RawConnection(vPath);
  try
    Check('C2 the file is user_version 8, DL_META schema_version 8',
      (vConn.ExecSQLScalar('PRAGMA user_version') = V8) and
      (string(vConn.ExecSQLScalar('SELECT META_VALUE FROM DL_META WHERE META_KEY = ''schema_version''')) = '8'));
    Check('C3 DL_ENUM_TYPES takes a row with the defaults filled (LEGACY_HELPER 0)',
      RaisedClass(procedure begin vConn.ExecSQL('INSERT INTO DL_ENUM_TYPES (ENUMTYPE, STORAGE_TYPE, BYTE_ENCODING) ' +
        'VALUES (''TINSPLEVEL'', ''SMALLINT'', ''twos-complement'')'); end) = '');
    Check('C4 DL_ENUMVALUES takes ordinal / legacy code / caption / filler',
      RaisedClass(procedure begin vConn.ExecSQL('INSERT INTO DL_ENUMVALUES (ENUMTYPE, EORDER, NAME, ESTRING, ORDINAL, ' +
        'LEGACY_CODE, CAPTION, IS_FILLER) VALUES (''TVERD'', 0, ''vdA'', ''A'', 65, ''A'', ''Accepted'', 0)'); end) = '');
    Check('C5 DL_INDEX_SEGMENTS refuses a second row with the same INDEX_NAME + POSITION',
      RaisedClass(procedure begin
        vConn.ExecSQL('INSERT INTO DL_INDEX_SEGMENTS VALUES (''IX_A'', 0, ''C1'')');
        vConn.ExecSQL('INSERT INTO DL_INDEX_SEGMENTS VALUES (''IX_A'', 0, ''C2'')');
      end) <> '');
    Check('C6 DL_TABLES_INFO.RELATION_KIND is required', RaisedClass(procedure begin
      vConn.ExecSQL('INSERT INTO DL_TABLES_INFO (TABLE_NAME) VALUES (''T1'')'); end) <> '');
  finally
    vConn.Free;
  end;
  Check('C7 OpenRepository opens and validates a schema-8 file',
    RaisedClass(procedure begin OpenRepository(vPath, True).Free; end) = '');
end;

function Cell(pConn: TFDConnection; const pSql: string): string;
var
  vValue: Variant;
begin
  vValue := pConn.ExecSQLScalar(pSql);
  Result := if VarIsNull(vValue) then '<NULL>' else string(vValue);
end;

procedure TestMigrate;
var
  vPath, vBefore: string;
  vConn: TFDConnection;
  vRes: TFrMigrateResult;
begin
  vPath := TPath.Combine(GDir, 'm7.dlrepo');
  CreateRepository(vPath, V7);
  vConn := OpenRepository(vPath, False);
  try
    vConn.ExecSQL('INSERT INTO "DL_ENUMVALUES" ("ENUMTYPE", "EORDER", "NAME", "ESTRING") VALUES (''TVERD'', 0, ''vdA'', ''A'')');
    vConn.ExecSQL('INSERT INTO "DL_GENERATORS" ("GENERATOR_NAME") VALUES (''GEN_ORDERS'')');
  finally
    vConn.Free;
  end;
  vBefore := TFile.ReadAllText(vPath, TEncoding.ANSI);
  vRes := MigrateRepository(vPath, False);
  Check('M1 v7 -> v15 dry run plan: seven ADD lists, one widened column, ten CREATEs (the four of schema 8, then DL_DATASET_HOMES, DL_FIELD_PROVENANCE, DL_GRID_VIEW_EVENTS, DL_DATASET_ORIGINS, DL_EVENT_SIDES, DL_DATASET_EVENTS), user_version 15', vRes.Plan =
    'v7 -> v15: add DL_FIELDS_INFO.' + Copy(FIELDS_ADD, 2, MaxInt).Replace(',', ', ') +
    ', LONG_LABEL, SENSITIVE, add DL_DATASETS_INFO.FIB_VERSION, add DL_ENUMVALUES.ORDINAL, LEGACY_CODE, CAPTION, IS_FILLER, add DL_ERROR_MESSAGES.FIB_VERSION, ' +
    'add DL_DOMAINS.COLLATION, DB_DESCRIPTION, add DL_CONSTRAINTS.CHECK_SOURCE, INDEX_NAME, INDEX_DESCENDING, ' +
    'add DL_GENERATORS.INITIAL_VALUE, INCREMENT_BY, DB_DESCRIPTION, widen DL_FIELDS_INFO.DESTTABLE 35 to 68, create DL_TABLES_INFO, DL_INDICES, DL_INDEX_SEGMENTS, ' +
    'DL_ENUM_TYPES, DL_DATASET_HOMES, DL_FIELD_PROVENANCE, DL_GRID_VIEW_EVENTS, DL_DATASET_ORIGINS, DL_EVENT_SIDES, DL_DATASET_EVENTS, ALIGNMENT -2 to NULL in 0 rows, user_version 15', vRes.Plan);
  Check('M2 the dry run changes no byte', TFile.ReadAllText(vPath, TEncoding.ANSI) = vBefore);
  vRes := MigrateRepository(vPath, True);
  Check('M3 v7 -> v15 apply', vRes.Applied);
  vConn := nil;
  try
    Check('M4 the migrated file opens and validates', RaisedClass(procedure begin vConn := OpenRepository(vPath, False); end) = '');
    if vConn <> nil then
    begin
      Check('M5 user_version 15, DL_META 15, the rows kept with NULL in the new cells',
        (RepoSchemaVersion(vConn) = V8 + 7) and (GetRepoMeta(vConn, 'schema_version') = '15') and
        (Cell(vConn, 'SELECT COUNT(*) FROM "DL_ENUMVALUES" WHERE "NAME" = ''vdA'' AND "ORDINAL" IS NULL AND ' +
          '"LEGACY_CODE" IS NULL AND "CAPTION" IS NULL AND "IS_FILLER" IS NULL') = '1') and
        (Cell(vConn, 'SELECT COUNT(*) FROM "DL_GENERATORS" WHERE "INITIAL_VALUE" IS NULL AND "INCREMENT_BY" IS NULL') = '1'));
      Check('M6 the seven new tables (schema 8: four, schema 9: DL_DATASET_HOMES, schema 10: DL_FIELD_PROVENANCE, schema 11: DL_GRID_VIEW_EVENTS) are there and empty', Cell(vConn, 'SELECT (SELECT COUNT(*) FROM "DL_TABLES_INFO") + ' +
        '(SELECT COUNT(*) FROM "DL_INDICES") + (SELECT COUNT(*) FROM "DL_INDEX_SEGMENTS") + (SELECT COUNT(*) FROM "DL_ENUM_TYPES") + (SELECT COUNT(*) FROM "DL_DATASET_HOMES") + (SELECT COUNT(*) FROM "DL_FIELD_PROVENANCE") + (SELECT COUNT(*) FROM "DL_GRID_VIEW_EVENTS")') = '0');
    end;
  finally
    vConn.Free;
  end;
  Check('M7 a second migrate is already current', MigrateRepository(vPath, True).AlreadyCurrent);
end;

procedure TestBackup;
var
  vPath, vRestored, vOldPath: string;
  vConn, vBack: TFDConnection;
  vText, vAgain, vOld: TStringList;
begin
  vPath := TPath.Combine(GDir, 'b8.dlrepo');
  CreateRepository(vPath, V8);
  vText := TStringList.Create;
  vAgain := TStringList.Create;
  vOld := TStringList.Create;
  try
    vConn := OpenRepository(vPath, False);
    try
      vConn.ExecSQL('INSERT INTO "DL_TABLES_INFO" ("TABLE_NAME", "RELATION_KIND", "DB_DESCRIPTION") VALUES ' +
        '(''ORDERS'', ''persistent'', ''Customer orders'')');
      vConn.ExecSQL('INSERT INTO "DL_INDEX_SEGMENTS" VALUES (''IX_ORDERS_DATE'', 0, ''ORDER_DATE'')');
      vConn.ExecSQL('INSERT INTO "DL_ENUM_TYPES" ("ENUMTYPE", "BYTE_ENCODING", "LEGACY_HELPER") VALUES (''TINSPLEVEL'', ' +
        '''twos-complement'', 1)');
      vConn.ExecSQL('INSERT INTO "DL_ENUMVALUES" ("ENUMTYPE", "EORDER", "NAME", "ESTRING", "ORDINAL", "LEGACY_CODE", "CAPTION") ' +
        'VALUES (''TVERD'', 0, ''vdA'', ''A'', 65, ''A'', ''Accepted'')');
      BackupRepositoryToStrings(vConn, vText);
    finally
      vConn.Free;
    end;
    Check('B1 the backup is #DLREPO 8 and carries the schema-8 rows', (vText.Count > 0) and (vText[0] = '#DLREPO 8') and
      vText.Text.Contains('#end DL_TABLES_INFO 1' + #13#10) and vText.Text.Contains('#end DL_INDEX_SEGMENTS 1' + #13#10) and
      vText.Text.Contains('#end DL_ENUM_TYPES 1' + #13#10) and vText.Text.Contains('LEGACY_CODE=A' + #13#10),
      Copy(vText.Text, 1, 40));
    vRestored := TPath.Combine(GDir, 'r8.dlrepo');
    CreateRepository(vRestored, V8);
    vBack := OpenRepository(vRestored, False);
    try
      RestoreRepositoryFromStrings(vBack, vText, False);
      BackupRepositoryToStrings(vBack, vAgain);
      Check('B2 restore + backup gives the same text', vAgain.Text = vText.Text);
    finally
      vBack.Free;
    end;
    vOldPath := TPath.Combine(GDir, 'o7.dlrepo');
    CreateRepository(vOldPath, V7);
    vConn := OpenRepository(vOldPath, False);
    try
      vConn.ExecSQL('INSERT INTO "DL_GENERATORS" ("GENERATOR_NAME") VALUES (''GEN_ORDERS'')');
      BackupRepositoryToStrings(vConn, vOld);
    finally
      vConn.Free;
    end;
    vRestored := TPath.Combine(GDir, 'r7.dlrepo');
    CreateRepository(vRestored, V8);
    vBack := OpenRepository(vRestored, False);
    try
      RestoreRepositoryFromStrings(vBack, vOld, False);
      vAgain.Clear;
      BackupRepositoryToStrings(vBack, vAgain);
      Check('B3 a #DLREPO 7 backup restores into schema 8: the same rows under #DLREPO 8, four empty trailers added',
        (vOld[0] = '#DLREPO 7') and (vAgain.Text = vOld.Text.Replace('#DLREPO 7', '#DLREPO 8').Replace('META_VALUE=7',
        'META_VALUE=8') + '#end DL_TABLES_INFO 0' + #13#10 + '#end DL_INDICES 0' + #13#10 + '#end DL_INDEX_SEGMENTS 0' + #13#10 +
        '#end DL_ENUM_TYPES 0' + #13#10), Copy(vAgain.Text, 1, 60));
    finally
      vBack.Free;
    end;
  finally
    vOld.Free;
    vAgain.Free;
    vText.Free;
  end;
end;

procedure Run(const pName: string; pProc: TProc);
begin
  try
    pProc;
  except
    on E: Exception do
      Check(pName + ' raised', False, E.ClassName + ': ' + E.Message);
  end;
end;

begin
  try
    GDir := TPath.Combine(TPath.GetTempPath, 'dl-v163-rgmodel-' + IntToStr(GetCurrentProcessId));
    TDirectory.CreateDirectory(GDir);
    try
      Run('shape', TestShape);
      Run('create', TestCreate);
      Run('migrate', TestMigrate);
      Run('backup', TestBackup);
    finally
      TDirectory.Delete(GDir, True);
    end;
  except
    on E: Exception do
    begin
      Inc(GFail);
      Writeln('FAIL unexpected ', E.ClassName, ': ', E.Message);
    end;
  end;
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then
    ExitCode := 1;
end.
