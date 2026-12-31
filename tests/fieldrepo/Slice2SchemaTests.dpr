program Slice2SchemaTests;

{$APPTYPE CONSOLE}

{ drag-lint 1.61 lane FRAME2 -- console tests for repository schema 7 (Field Repository slice 2, design
  docs\superpowers\specs\2026-11-30-fieldrepo-slice2-design.md, contract C:\TEMP\claude\lanes\v161\CONTRACTS-161.md
  section 2): the table DL_GRID_CONTAINERS, DL_FIELDS_INFO.LOOKUP_DATASET / LOOKUP_CACHE / FIELD_PROPS and
  DL_GRID_COLUMNS.CONTAINER_NAME / ROW_INDEX / COL_INDEX / LAYOUT; create, migrate v6 -> v7, text backup / restore.
  Names are spelled out as strings on purpose: the file compiles against a schema-6 build too and FAILS there (RED).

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
  DRagLint.FieldRepo.TextBackup in '..\..\src\sql\DRagLint.FieldRepo.TextBackup.pas',
  DRagLint.FieldRepo.Kinds in '..\..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.FieldRepo.EventSide in '..\..\src\sql\DRagLint.FieldRepo.EventSide.pas',
  DRagLint.FieldRepo.Migrate in '..\..\src\sql\DRagLint.FieldRepo.Migrate.pas',
  DRagLint.Core.PageHint in '..\..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.RuleFiles in '..\..\src\core\DRagLint.Core.RuleFiles.pas',
  DRagLint.Core.FormText in '..\..\src\core\DRagLint.Core.FormText.pas';

const
  CRLF = #13#10;
  SLICE2 = 7;
  CONTAINERS = 'DL_GRID_CONTAINERS';
  FIELD_COLS = ',LOOKUP_DATASET,LOOKUP_CACHE,FIELD_PROPS';
  GRID_COLS = ',CONTAINER_NAME,ROW_INDEX,COL_INDEX,LAYOUT';
  CONTAINER_COLS = 'FORM_NAME,VIEW_NAME,CONTAINER_NAME,CONTAINER_KIND,CONTAINER_INDEX,PARENT_NAME,CAPTION,WIDTH,PROPERTIES';
  INSERT_BAND = 'INSERT INTO "DL_GRID_CONTAINERS" ("FORM_NAME", "VIEW_NAME", "CONTAINER_NAME", "CONTAINER_KIND", ' +
    '"CONTAINER_INDEX", "CAPTION", "WIDTH") VALUES (''frmOrders'', ''bvOrders'', ''Band0'', ''band'', 0, ''Order'', 200)';

{$I Schema8Pins.inc}

var
  GPass: Integer = 0;
  GFail: Integer = 0;
  GDir: string;
  GSeq: Integer = 0;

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

function NewPath: string;
begin
  Inc(GSeq);
  Result := TPath.Combine(GDir, 's' + IntToStr(GSeq) + '.dlrepo');
end;

function TablesOf(pVersion: Integer): TArray<TRepoTable>;
begin
  Result := nil;
  if pVersion <= REPO_SCHEMA_VERSION then
    Result := RepoTablesFor(pVersion);
end;

function ColumnNames(pVersion: Integer; const pTable: string): string;
{$I Schema8Pins.inc}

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
{$I Schema8Pins.inc}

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
{$I Schema8Pins.inc}

var
  vTable: TRepoTable;
begin
  Result := '';
  for vTable in TablesOf(pVersion) do
    Result := Result + IfThen(Result = '', '', ',') + vTable.Name;
end;

function Cell(pConn: TFDConnection; const pSql: string): string;
{$I Schema8Pins.inc}

var
  vValue: Variant;
begin
  vValue := pConn.ExecSQLScalar(pSql);
  Result := if VarIsNull(vValue) then '<NULL>' else string(vValue);
end;

procedure TestShape;
begin
  Check('S1 schema 7 is followed by schema 8 (1.63 contract C3), then schema 9 (1.67 TT-1), then schemas 10 and 11 (1.69) and schema 12 (1.71), schemas 13 and 14 (2.9) and the current schema 15 (2.15)', (REPO_SCHEMA_VERSION_REGEN = SLICE2 + 1) and (REPO_SCHEMA_VERSION_HOMES = REPO_SCHEMA_VERSION_REGEN + 1) and (REPO_SCHEMA_VERSION_PROVENANCE = REPO_SCHEMA_VERSION_HOMES + 1) and (REPO_SCHEMA_VERSION = REPO_SCHEMA_VERSION_PROVENANCE + 5), IntToStr(REPO_SCHEMA_VERSION));
  Check('S2 schema 7 = the tables of schema 6, then DL_GRID_CONTAINERS', TableNames(SLICE2) = TableNames(6) + ',' + CONTAINERS,
    TableNames(SLICE2));
  Check('S3 DL_FIELDS_INFO 7 = 6 + LOOKUP_DATASET, LOOKUP_CACHE, FIELD_PROPS (last, in this order)',
    ColumnNames(SLICE2, 'DL_FIELDS_INFO') = ColumnNames(6, 'DL_FIELDS_INFO') + FIELD_COLS, ColumnNames(SLICE2, 'DL_FIELDS_INFO'));
  Check('S4 DL_GRID_COLUMNS 7 = 6 + CONTAINER_NAME, ROW_INDEX, COL_INDEX, LAYOUT (last, in this order)',
    ColumnNames(SLICE2, 'DL_GRID_COLUMNS') = ColumnNames(6, 'DL_GRID_COLUMNS') + GRID_COLS, ColumnNames(SLICE2, 'DL_GRID_COLUMNS'));
  Check('S5 DL_GRID_CONTAINERS columns', ColumnNames(SLICE2, CONTAINERS) = CONTAINER_COLS, ColumnNames(SLICE2, CONTAINERS));
  Check('S6 DL_GRID_CONTAINERS key = FORM_NAME, VIEW_NAME, CONTAINER_NAME', PkNames(SLICE2, CONTAINERS) =
    'FORM_NAME,VIEW_NAME,CONTAINER_NAME', PkNames(SLICE2, CONTAINERS));
  Check('S7 control: schema 6 has no DL_GRID_CONTAINERS and none of the seven columns',
    (not TableNames(6).Contains(CONTAINERS)) and (not ColumnNames(6, 'DL_FIELDS_INFO').Contains('LOOKUP_DATASET')) and
    (not ColumnNames(6, 'DL_GRID_COLUMNS').Contains('CONTAINER_NAME')) and (ColumnNames(6, 'DL_GRID_COLUMNS') <> ''));
  Check('S8 RepoTablesFor(15) raises (control: the range ends at 14, 2.9 FEV29-C)', RaisedClass(procedure begin RepoTablesFor(REPO_SCHEMA_VERSION + 1); end) = 'ERepoError');
end;

procedure TestCreate;
{$I Schema8Pins.inc}

var
  vConn: TFDConnection;
  vPath: string;
begin
  vPath := NewPath;
  CreateRepository(vPath, REPO_SCHEMA_VERSION);
  vConn := OpenRepository(vPath, False);
  try
    Check('C1 a new repository is user_version 15, DL_META 15 (1.69)', (RepoSchemaVersion(vConn) = REPO_SCHEMA_VERSION) and
      (GetRepoMeta(vConn, 'schema_version') = IntToStr(REPO_SCHEMA_VERSION)), IntToStr(RepoSchemaVersion(vConn)));
    Check('C2 a band row goes in', RaisedClass(procedure begin vConn.ExecSQL(INSERT_BAND); end) = '');
    Check('C3 the same key twice is refused', RaisedClass(procedure begin vConn.ExecSQL(INSERT_BAND); end) <> '');
    Check('C4 an unstated PARENT_NAME / PROPERTIES is NULL', (Cell(vConn, 'SELECT "PARENT_NAME" FROM "DL_GRID_CONTAINERS"') = '<NULL>')
      and (Cell(vConn, 'SELECT "PROPERTIES" FROM "DL_GRID_CONTAINERS"') = '<NULL>'));
    Check('C5 a container needs its kind (NOT NULL)', RaisedClass(procedure begin vConn.ExecSQL('INSERT INTO "DL_GRID_CONTAINERS" ' +
      '("FORM_NAME", "VIEW_NAME", "CONTAINER_NAME", "CONTAINER_INDEX") VALUES (''f'', ''v'', ''g'', 0)'); end) <> '');
    Check('C6 the new field and grid cells take values', RaisedClass(procedure begin
      vConn.ExecSQL('INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND", "LOOKUP_DATASET", "LOOKUP_CACHE", ' +
        '"FIELD_PROPS") VALUES (''ORDERS'', ''UNIT_NAME'', 3, ''dmMain.qryUnits'', 1, ''ReadOnly=True'')');
      vConn.ExecSQL('INSERT INTO "DL_GRID_COLUMNS" ("FORM_NAME", "VIEW_NAME", "COLUMN_NAME", "TABLE_NAME", "FIELD_NAME", ' +
        '"COLUMN_INDEX", "CONTAINER_NAME", "ROW_INDEX", "COL_INDEX", "LAYOUT") VALUES (''frmOrders'', ''bvOrders'', ''bvOrdersQTY'', ' +
        '''ORDERS'', ''QTY'', 0, ''Band0'', 1, 2, ''Position.LineCount=2'')');
      end) = '');
  finally
    vConn.Free;
  end;
end;

procedure TestMigrate;
{$I Schema8Pins.inc}

var
  vPath, vBefore: string;
  vConn: TFDConnection;
  vRes: TFrMigrateResult;
begin
  vPath := NewPath;
  CreateRepository(vPath, 6);
  vConn := OpenRepository(vPath, False);
  try
    vConn.ExecSQL('INSERT INTO "DL_GRID_COLUMNS" ("FORM_NAME", "VIEW_NAME", "COLUMN_NAME", "TABLE_NAME", "FIELD_NAME", ' +
      '"COLUMN_INDEX", "CAPTION") VALUES (''frmOrders'', ''tvOrders'', ''tvOrdersQTY'', ''ORDERS'', ''QTY'', 0, ''Qty'')');
  finally
    vConn.Free;
  end;
  vBefore := TFile.ReadAllText(vPath, TEncoding.ANSI);
  vRes := MigrateRepository(vPath, False);
  Check('M1 v6 -> v7 dry run plan: three + four columns, one CREATE', vRes.Plan =
    Pin15('v6 -> v7: add DL_FIELDS_INFO.LOOKUP_DATASET, LOOKUP_CACHE, FIELD_PROPS, add DL_GRID_COLUMNS.CONTAINER_NAME, ROW_INDEX, ' +
    'COL_INDEX, LAYOUT, create DL_GRID_CONTAINERS, ALIGNMENT -2 to NULL in 0 rows, user_version 7'), vRes.Plan);
  Check('M2 the dry run changes no byte', TFile.ReadAllText(vPath, TEncoding.ANSI) = vBefore);
  vRes := MigrateRepository(vPath, True);
  Check('M3 v6 -> v7 apply', vRes.Applied);
  vConn := nil;
  try
    Check('M4 the migrated file opens and validates', RaisedClass(procedure begin vConn := OpenRepository(vPath, False); end) = '');
    if vConn <> nil then
    begin
      Check('M5 user_version 7, DL_META 7, the row kept with NULL in the four new cells',
        (RepoSchemaVersion(vConn) = REPO_SCHEMA_VERSION) and (GetRepoMeta(vConn, 'schema_version') = IntToStr(REPO_SCHEMA_VERSION)) and
        (Cell(vConn, 'SELECT "CAPTION" FROM "DL_GRID_COLUMNS"') = 'Qty') and
        (Cell(vConn, 'SELECT COUNT(*) FROM "DL_GRID_COLUMNS" WHERE "CONTAINER_NAME" IS NULL AND "ROW_INDEX" IS NULL AND ' +
          '"COL_INDEX" IS NULL AND "LAYOUT" IS NULL') = '1'));
      Check('M6 the new table is there and empty', Cell(vConn, 'SELECT COUNT(*) FROM "DL_GRID_CONTAINERS"') = '0');
    end;
  finally
    vConn.Free;
  end;
  Check('M7 a second migrate is already current', MigrateRepository(vPath, True).AlreadyCurrent);
end;

procedure TestBackup;
{$I Schema8Pins.inc}

var
  vPath, vRestored: string;
  vConn, vBack: TFDConnection;
  vText: TStringList;
  vAgain: TStringList;
begin
  vPath := NewPath;
  CreateRepository(vPath, REPO_SCHEMA_VERSION);
  vText := TStringList.Create;
  vAgain := TStringList.Create;
  try
    vConn := OpenRepository(vPath, False);
    try
      vConn.ExecSQL(INSERT_BAND);
      vConn.ExecSQL('INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND", "LOOKUP_DATASET") VALUES ' +
        '(''ORDERS'', ''UNIT_NAME'', 3, ''qryUnits'')');
      BackupRepositoryToStrings(vConn, vText);
    finally
      vConn.Free;
    end;
    Check('B1 the backup is #DLREPO 15 and carries the container row and the new cell', (vText.Count > 0) and
      (vText[0] = '#DLREPO 15') and vText.Text.Contains('#end DL_GRID_CONTAINERS 1' + CRLF) and
      vText.Text.Contains('LOOKUP_DATASET=qryUnits' + CRLF), Copy(vText.Text, 1, 40));
    vRestored := NewPath;
    CreateRepository(vRestored, REPO_SCHEMA_VERSION);
    vBack := OpenRepository(vRestored, False);
    try
      RestoreRepositoryFromStrings(vBack, vText, False);
      BackupRepositoryToStrings(vBack, vAgain);
      Check('B2 restore + backup gives the same text', vAgain.Text = vText.Text);
      Check('B3 the restored band row', Cell(vBack, 'SELECT "CAPTION" || ''/'' || "WIDTH" || ''/'' || "CONTAINER_KIND" FROM ' +
        '"DL_GRID_CONTAINERS"') = 'Order/200/band');
    finally
      vBack.Free;
    end;
  finally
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
  GDir := TPath.Combine(TPath.GetTempPath, 'drag-lint-v161-slice2schema-' + IntToStr(GetCurrentProcessId));
  TDirectory.CreateDirectory(GDir);
  try
    Run('shape', TestShape);
    Run('create', TestCreate);
    Run('migrate', TestMigrate);
    Run('backup', TestBackup);
  finally
    TDirectory.Delete(GDir, True);
  end;
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then
    ExitCode := 1;
end.