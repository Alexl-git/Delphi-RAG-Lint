program RegenSchemaTests;

{$APPTYPE CONSOLE}

{ drag-lint 1.63 lane RG-MODEL -- console tests for contract C3, repository schema 8 (PLAN-163 G1 + N1 + addendum E2a;
  REGEN spec 2.1 read with the 7 -> 8 erratum of PLAN-163 0.3). Commit 1 pins the TABLE SET of schema 8: the columns
  appended to existing tables, the four new tables and their keys; a file can be created at schema 8. The current
  schema stays 7 until RG-MODEL.1 flips it (migration 7 -> 8, #DLREPO 8, capture).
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
  DRagLint.FieldRepo.Schema in '..\..\src\sql\DRagLint.FieldRepo.Schema.pas',
  DRagLint.FieldRepo.Kinds in '..\..\src\sql\DRagLint.FieldRepo.Kinds.pas';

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
  Check('S15 RepoTablesFor(9) raises (the range ends at 8)', RaisedClass(procedure begin RepoTablesFor(V8 + 1); end) = 'ERepoError');
  Check('S16 stub stage: the current schema is still 7 (RG-MODEL.1 flips it with the 7 -> 8 migration)',
    REPO_SCHEMA_VERSION = V7, IntToStr(REPO_SCHEMA_VERSION));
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
  Check('C7 stub stage: OpenRepository refuses a schema-8 file while the current schema is 7',
    RaisedClass(procedure begin OpenRepository(vPath, True).Free; end) = 'ERepoSchemaError');
end;

begin
  try
    GDir := TPath.Combine(TPath.GetTempPath, 'dl-v163-rgmodel-' + IntToStr(GetCurrentProcessId));
    TDirectory.CreateDirectory(GDir);
    try
      TestShape;
      TestCreate;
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
