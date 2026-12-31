program GridModelTests;

{$APPTYPE CONSOLE}

{ drag-lint 1.60 lane FRAME -- console tests for repository schema 6 and the grid model
  (DRagLint.FieldRepo.GridModel; contract C:\TEMP\claude\lanes\v160\CONTRACTS.md section 7): the five schema-6 columns,
  migrate 5 -> 6, the pure name / event encodings, DL_GRID_COLUMNS round trip per view, unbound entries as FIELD_KIND 10
  rows of DL_FIELDS_INFO, the text backup round trip of the new cells. Fixture repositories only, all under %TEMP%.
  Output: one PASS / FAIL line per check, then "SUMMARY pass=N fail=M". Exit code 0 only when fail=0. }

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.Variants,
  Data.DB,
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
  DRagLint.FieldRepo.GridModel in '..\..\src\sql\DRagLint.FieldRepo.GridModel.pas',
  DRagLint.Core.PageHint in '..\..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.RuleFiles in '..\..\src\core\DRagLint.Core.RuleFiles.pas',
  DRagLint.Core.FormText in '..\..\src\core\DRagLint.Core.FormText.pas';

const
  CRLF = #13#10;
  FORM = 'frmOrders';
  VIEW_A = 'tvOrders';
  VIEW_B = 'grdLines';
  TABLE = 'ORDERS';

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
  Result := TPath.Combine(GDir, 'm' + IntToStr(GSeq) + '.dlrepo');
end;

function ColumnNames(pVersion: Integer; const pTable: string): string;
{$I Schema8Pins.inc}

var
  vTable: TRepoTable;
  vCol: TRepoColumn;
begin
  Result := '';
  for vTable in RepoTablesFor(pVersion) do
    if vTable.Name = pTable then
      for vCol in vTable.Columns do
        Result := Result + IfThen(Result = '', '', ',') + vCol.Name;
end;

function TableNames(pVersion: Integer): string;
{$I Schema8Pins.inc}

var
  vTable: TRepoTable;
begin
  Result := '';
  for vTable in RepoTablesFor(pVersion) do
    Result := Result + IfThen(Result = '', '', ',') + vTable.Name;
end;

function Ev(const pEvent, pHandler: string): TFrColumnEvent;
begin
  Result.Event := pEvent;
  Result.Handler := pHandler;
end;

function GridCol(const pView, pColumn, pField: string; pIndex: Integer): TFrGridColumnInfo;
begin
  Result := Default(TFrGridColumnInfo);
  Result.Column.FormName := FORM;
  Result.Column.ViewName := pView;
  Result.Column.ColumnName := pColumn;
  Result.Column.TableName := TABLE;
  Result.Column.FieldName := pField;
  Result.Column.ColumnIndex := pIndex;
end;

function Entry(const pName: string; pKind: TFrUnboundKind): TFrUnboundEntry;
begin
  Result := Default(TFrUnboundEntry);
  Result.TableName := TABLE;
  Result.EntryName := pName;
  Result.Kind := pKind;
end;

function NewRepo(pVersion: Integer): TFDConnection;
{$I Schema8Pins.inc}

var
  vPath: string;
begin
  vPath := NewPath;
  CreateRepository(vPath, pVersion);
  Result := OpenRepository(vPath, False);
end;

procedure TestSchema;
{$I Schema8Pins.inc}

var
  vConn: TFDConnection;
begin
  Check('S1 schema 6 brought the grid columns; the current schema is 6 or later (1.61: 7)', (REPO_SCHEMA_VERSION >= 6) and
    (REPO_SCHEMA_VERSION_GRID = 6));
  Check('S2 schema 6 has the tables of schema 5, no new table', TableNames(6) = TableNames(5), TableNames(6));
  Check('S3 DL_GRID_COLUMNS of schema 6 = schema 5 + VIEW_CLASS, CAPTION, WIDTH, EVENT_NAMES',
    ColumnNames(6, REPO_TABLE_GRID_COLUMNS) = ColumnNames(5, REPO_TABLE_GRID_COLUMNS) + ',VIEW_CLASS,CAPTION,WIDTH,EVENT_NAMES',
    ColumnNames(6, REPO_TABLE_GRID_COLUMNS));
  Check('S4 DL_FIELDS_INFO of schema 6 = schema 5 + UNBOUND_KIND',
    ColumnNames(6, 'DL_FIELDS_INFO') = ColumnNames(5, 'DL_FIELDS_INFO') + ',UNBOUND_KIND', ColumnNames(6, 'DL_FIELDS_INFO'));
  vConn := NewRepo(REPO_SCHEMA_VERSION);
  try
    Check('S5 a new repository is user_version 7, DL_META 7', (RepoSchemaVersion(vConn) = REPO_SCHEMA_VERSION) and
      (GetRepoMeta(vConn, 'schema_version') = IntToStr(REPO_SCHEMA_VERSION)));
  finally
    vConn.Free;
  end;
end;

procedure TestMigrate;
{$I Schema8Pins.inc}

var
  vPath: string;
  vConn: TFDConnection;
  vRes: TFrMigrateResult;
begin
  vPath := NewPath;
  CreateRepository(vPath, 5);
  vConn := OpenRepository(vPath, False);
  try
    vConn.ExecSQL('INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND") VALUES (''ORDERS'', ''ICON'', 10)');
    vConn.ExecSQL('INSERT INTO "DL_GRID_COLUMNS" ("FORM_NAME", "VIEW_NAME", "COLUMN_NAME", "TABLE_NAME", "FIELD_NAME", ' +
      '"COLUMN_INDEX") VALUES (''frmOrders'', ''tvOrders'', ''tvOrdersICON'', ''ORDERS'', ''ICON'', 0)');
    Check('M1 grid functions refuse a schema-5 repository', (RaisedClass(procedure begin LoadGridColumns(vConn, FORM, '') end) =
      'EFrGridModelError') and (RaisedClass(procedure begin LoadUnboundEntries(vConn, TABLE) end) = 'EFrGridModelError'));
  finally
    vConn.Free;
  end;
  vRes := MigrateRepository(vPath, False);
  Check('M2 v5 -> v7 dry run plan: the schema-6 and schema-7 columns in two tables, the schema-7 CREATE', vRes.Plan =
    Pin15('v5 -> v7: add DL_FIELDS_INFO.UNBOUND_KIND, LOOKUP_DATASET, LOOKUP_CACHE, FIELD_PROPS, add DL_GRID_COLUMNS.VIEW_CLASS, CAPTION, WIDTH, EVENT_NAMES, CONTAINER_NAME, ROW_INDEX, COL_INDEX, LAYOUT, ' +
    'create DL_GRID_CONTAINERS, ALIGNMENT -2 to NULL in 0 rows, user_version 7'), vRes.Plan);
  vRes := MigrateRepository(vPath, True);
  Check('M3 v5 -> v7 apply', vRes.Applied);
  vConn := OpenRepository(vPath, False);
  try
    Check('M4 migrated: user_version 15, DL_META 15', (RepoSchemaVersion(vConn) = REPO_SCHEMA_VERSION) and (GetRepoMeta(vConn, 'schema_version') = IntToStr(REPO_SCHEMA_VERSION)));
    var vCols := LoadGridColumns(vConn, FORM, '');
    var vEntries := LoadUnboundEntries(vConn, TABLE);
    Check('M5 the pre-6 rows read: view class TcxGridDBTableView, NULL UNBOUND_KIND = graphic, column unbound graphic',
      (Length(vCols) = 1) and (vCols[0].ViewClass = fgvCxGridDBTableView) and (vCols[0].UnboundKind = fukGraphic) and
      (Length(vEntries) = 1) and (vEntries[0].Kind = fukGraphic) and (vEntries[0].EntryName = 'ICON'));
  finally
    vConn.Free;
  end;
end;

procedure TestNames;
{$I Schema8Pins.inc}

var
  vClass: TFrGridViewClass;
  vEvents: TArray<TFrColumnEvent>;
begin
  Check('N1 view class names', (FrViewClassName(fgvCxGridDBTableView) = 'TcxGridDBTableView') and
    (FrViewClassName(fgvDBGrid) = 'TDBGrid'));
  Check('N2 view class from name, case-insensitive', FrViewClassFromName('tdbgrid', vClass) and (vClass = fgvDBGrid) and
    FrViewClassFromName('TcxGridDBTableView', vClass) and (vClass = fgvCxGridDBTableView));
  Check('N3 1.61 (schema 7): the banded and the layout view are known, a card view is not',
    FrViewClassFromName('TcxGridDBBandedTableView', vClass) and (vClass = fgvCxGridDBBandedTableView) and
    (FrViewClassName(fgvCxGridDBBandedTableView) = 'TcxGridDBBandedTableView') and
    FrViewClassFromName('tcxgriddblayoutview', vClass) and (vClass = fgvCxGridDBLayoutView) and
    (FrViewClassName(fgvCxGridDBLayoutView) = 'TcxGridDBLayoutView') and not FrViewClassFromName('TcxGridDBCardView', vClass));
  Check('N4 unbound kind names', (FrUnboundKindName(fukNone) = '') and (FrUnboundKindName(fukGraphic) = 'graphic') and
    (FrUnboundKindName(fukText) = 'text'));
  Check('N5 unbound kind from name: '''' = graphic, TEXT = text', (FrUnboundKindFromName('') = fukGraphic) and
    (FrUnboundKindFromName('graphic') = fukGraphic) and (FrUnboundKindFromName('TEXT') = fukText));
  Check('N6 an unknown unbound kind raises', RaisedClass(procedure begin FrUnboundKindFromName('picture') end) = 'EFrGridModelError');
  Check('E1 no events encode as ''''', EncodeColumnEvents(nil) = '');
  Check('E2 events encode as Event=Handler lines, CRLF between, none after the last',
    EncodeColumnEvents([Ev('OnGetDisplayText', 'tvQTYGetText'), Ev('OnCustomDrawCell', 'tvQTYDraw')]) =
    'OnGetDisplayText=tvQTYGetText' + CRLF + 'OnCustomDrawCell=tvQTYDraw');
  vEvents := DecodeColumnEvents('OnGetDisplayText=tvQTYGetText' + #10 + #10 + 'OnCustomDrawCell=tvQTYDraw' + CRLF);
  Check('E3 decode accepts LF, skips blank lines, keeps order', (Length(vEvents) = 2) and
    (vEvents[0].Event = 'OnGetDisplayText') and (vEvents[0].Handler = 'tvQTYGetText') and
    (vEvents[1].Event = 'OnCustomDrawCell') and (vEvents[1].Handler = 'tvQTYDraw'));
  Check('E4 decode of '''' is no events', Length(DecodeColumnEvents('')) = 0);
  Check('E5 a line without = or with an empty side raises', (RaisedClass(procedure begin DecodeColumnEvents('OnClick') end) =
    'EFrGridModelError') and (RaisedClass(procedure begin DecodeColumnEvents('=X') end) = 'EFrGridModelError') and
    (RaisedClass(procedure begin DecodeColumnEvents('A=B=C') end) = 'EFrGridModelError'));
  Check('E6 encode refuses = in a name and an empty handler', (RaisedClass(procedure begin EncodeColumnEvents([Ev('A=B', 'H')]) end) =
    'EFrGridModelError') and (RaisedClass(procedure begin EncodeColumnEvents([Ev('OnClick', '')]) end) = 'EFrGridModelError'));
end;

procedure TestGridColumns;
{$I Schema8Pins.inc}

var
  vConn: TFDConnection;
  vA0, vA1, vB0: TFrGridColumnInfo;
  vCols: TArray<TFrGridColumnInfo>;
begin
  vConn := NewRepo(REPO_SCHEMA_VERSION);
  try
    vA0 := GridCol(VIEW_A, 'tvOrdersQTY', 'QTY', 0);
    vA0.Caption := 'Qty';
    vA0.Width := 64;
    vA0.Column.PropertiesClassName := 'TcxCalcEditProperties';
    vA0.Column.Properties := 'Properties.DisplayFormat = ''0.00''';
    vA0.Events := [Ev('OnGetDisplayText', 'tvOrdersQTYGetDisplayText')];
    vA1 := GridCol(VIEW_A, 'tvOrdersNAME', 'NAME', 1);
    vB0 := GridCol(VIEW_B, 'Columns[0]', 'QTY', 0);
    vB0.ViewClass := fgvDBGrid;
    vB0.Caption := 'Quantity';
    SaveGridView(vConn, FORM, VIEW_A, [vA1, vA0]);
    SaveGridView(vConn, FORM, VIEW_B, [vB0]);
    vCols := LoadGridColumns(vConn, 'FRMORDERS', '');
    Check('G1 every view of the form, by VIEW_NAME then COLUMN_INDEX', (Length(vCols) = 3) and
      (vCols[0].Column.ViewName = VIEW_B) and (vCols[1].Column.ColumnName = 'tvOrdersQTY') and
      (vCols[2].Column.ColumnName = 'tvOrdersNAME'), IntToStr(Length(vCols)));
    if Length(vCols) = 3 then
    begin
      Check('G2 every cell round-trips', (vCols[1].Caption = 'Qty') and (vCols[1].Width = 64) and
        (vCols[1].Column.PropertiesClassName = 'TcxCalcEditProperties') and
        (vCols[1].Column.Properties = 'Properties.DisplayFormat = ''0.00''') and (Length(vCols[1].Events) = 1) and
        (vCols[1].Events[0].Handler = 'tvOrdersQTYGetDisplayText') and (vCols[1].Column.TableName = TABLE) and
        (vCols[1].Column.FieldName = 'QTY') and (vCols[1].ViewClass = fgvCxGridDBTableView) and not vCols[1].IsUnbound);
      Check('G3 a TDBGrid column: class, caption, unstated width = 0, no events', (vCols[0].ViewClass = fgvDBGrid) and
        (vCols[0].Caption = 'Quantity') and (vCols[0].Width = 0) and (Length(vCols[0].Events) = 0));
    end;
    Check('G4 one view only', Length(LoadGridColumns(vConn, FORM, VIEW_B)) = 1);
    SaveGridView(vConn, FORM, VIEW_A, [vA0]);
    Check('G5 save replaces the rows of that view only', (Length(LoadGridColumns(vConn, FORM, VIEW_A)) = 1) and
      (Length(LoadGridColumns(vConn, FORM, VIEW_B)) = 1));
    SaveGridView(vConn, FORM, VIEW_A, []);
    Check('G6 an empty save deletes the view', Length(LoadGridColumns(vConn, FORM, VIEW_A)) = 0);
    Check('G7 a column of another view raises', RaisedClass(procedure begin SaveGridView(vConn, FORM, VIEW_A, [vB0]) end) =
      'EFrGridModelError');
    Check('G8 two columns with one name raise', RaisedClass(procedure begin SaveGridView(vConn, FORM, VIEW_A, [vA0, vA0]) end) =
      'EFrGridModelError');
    Check('G9 an unknown form gives no columns', Length(LoadGridColumns(vConn, 'frmNone', '')) = 0);
  finally
    vConn.Free;
  end;
end;

procedure TestUnbound;
{$I Schema8Pins.inc}

var
  vConn: TFDConnection;
  vIcon, vText: TFrUnboundEntry;
  vEntries: TArray<TFrUnboundEntry>;
  vCol: TFrGridColumnInfo;
begin
  vConn := NewRepo(REPO_SCHEMA_VERSION);
  try
    vConn.ExecSQL('INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME") VALUES (''ORDERS'', ''QTY'')');
    vIcon := Entry('STATUS_ICON', fukGraphic);
    vIcon.Caption := 'Status';
    vIcon.Width := 24;
    vIcon.DrawCellBody := 'ADone := True;';
    vText := Entry('FULL_NAME', fukText);
    vText.DisplayTextBody := 'AText := ''x'';';
    SaveUnboundEntry(vConn, vIcon);
    SaveUnboundEntry(vConn, vText);
    vEntries := LoadUnboundEntries(vConn, 'orders');
    Check('U1 the entries of the table in rowid order, data fields left out', (Length(vEntries) = 2) and
      (vEntries[0].EntryName = 'STATUS_ICON') and (vEntries[1].EntryName = 'FULL_NAME'), IntToStr(Length(vEntries)));
    if Length(vEntries) = 2 then
      Check('U2 every cell round-trips', (vEntries[0].Kind = fukGraphic) and (vEntries[0].Caption = 'Status') and
        (vEntries[0].Width = 24) and (vEntries[0].DrawCellBody = 'ADone := True;') and (vEntries[0].DisplayTextBody = '') and
        (vEntries[1].Kind = fukText) and (vEntries[1].DisplayTextBody = 'AText := ''x'';') and (vEntries[1].TableName = TABLE));
    Check('U3 the rows are FIELD_KIND 10', vConn.ExecSQLScalar('SELECT COUNT(*) FROM "DL_FIELDS_INFO" WHERE "FIELD_KIND" = 10') = 2);
    vConn.ExecSQL('UPDATE "DL_FIELDS_INFO" SET "NOTES" = ''keep me'' WHERE "FIELD_NAME" = ''FULL_NAME''');
    vText.Caption := 'Name';
    SaveUnboundEntry(vConn, vText);
    Check('U4 an update keeps the other cells and the row position',
      (VarToStr(vConn.ExecSQLScalar('SELECT "NOTES" FROM "DL_FIELDS_INFO" WHERE "FIELD_NAME" = ''FULL_NAME''')) = 'keep me') and
      (LoadUnboundEntries(vConn, TABLE)[1].Caption = 'Name') and
      (vConn.ExecSQLScalar('SELECT COUNT(*) FROM "DL_FIELDS_INFO"') = 3));
    Check('U5 a data field of the same name raises', RaisedClass(procedure begin SaveUnboundEntry(vConn, Entry('QTY', fukText)) end) =
      'EFrGridModelError');
    Check('U6 kind none raises', RaisedClass(procedure begin SaveUnboundEntry(vConn, Entry('X', fukNone)) end) = 'EFrGridModelError');
    vCol := GridCol(VIEW_A, 'tvOrdersFULL_NAME', 'FULL_NAME', 0);
    SaveGridView(vConn, FORM, VIEW_A, [vCol, GridCol(VIEW_A, 'tvOrdersQTY', 'QTY', 1)]);
    var vCols := LoadGridColumns(vConn, FORM, VIEW_A);
    Check('U7 a column on an entry reads its kind; a data column is bound', (Length(vCols) = 2) and
      (vCols[0].UnboundKind = fukText) and vCols[0].IsUnbound and (vCols[1].UnboundKind = fukNone));
  finally
    vConn.Free;
  end;
end;

procedure TestBackup;
{$I Schema8Pins.inc}

var
  vConn, vBack: TFDConnection;
  vCol: TFrGridColumnInfo;
  vText: string;
  vPath, vRestored: string;
begin
  vPath := NewPath;
  CreateRepository(vPath, REPO_SCHEMA_VERSION);
  vConn := OpenRepository(vPath, False);
  try
    vCol := GridCol(VIEW_A, 'tvOrdersQTY', 'QTY', 0);
    vCol.Caption := 'Qty';
    vCol.Width := 70;
    vCol.Events := [Ev('OnGetDisplayText', 'H1'), Ev('OnCustomDrawCell', 'H2')];
    SaveGridView(vConn, FORM, VIEW_A, [vCol]);
    SaveUnboundEntry(vConn, Entry('NOTE_TEXT', fukText));
    BackupRepository(vConn, vPath + '.txt');
  finally
    vConn.Free;
  end;
  vText := TFile.ReadAllText(vPath + '.txt');
  Check('B1 the backup is #DLREPO 15 and holds the new cells', vText.StartsWith('#DLREPO 15') and vText.Contains('CAPTION=Qty') and
    vText.Contains('WIDTH=70') and vText.Contains('UNBOUND_KIND=text') and vText.Contains('VIEW_CLASS=TcxGridDBTableView'));
  vRestored := NewPath;
  CreateRepository(vRestored, REPO_SCHEMA_VERSION);
  vBack := OpenRepository(vRestored, False);
  try
    RestoreRepository(vBack, vPath + '.txt', False);
    var vCols := LoadGridColumns(vBack, FORM, VIEW_A);
    Check('B2 restore gives the same column back, events included', (Length(vCols) = 1) and (vCols[0].Width = 70) and
      (Length(vCols[0].Events) = 2) and (vCols[0].Events[1].Handler = 'H2'));
    Check('B3 restore gives the entry back', (Length(LoadUnboundEntries(vBack, TABLE)) = 1) and
      (LoadUnboundEntries(vBack, TABLE)[0].Kind = fukText));
  finally
    vBack.Free;
  end;
end;

function Band(const pView, pName: string; pIndex: Integer; const pParent: string): TFrGridContainer;
begin
  Result := Default(TFrGridContainer);
  Result.FormName := FORM;
  Result.ViewName := pView;
  Result.Name := pName;
  Result.Kind := fckBand;
  Result.Index := pIndex;
  Result.ParentName := pParent;
end;

function ContainerKeys(const pItems: TArray<TFrGridContainer>): string;
{$I Schema8Pins.inc}

var
  vItem: TFrGridContainer;
begin
  Result := '';
  for vItem in pItems do
    Result := Result + IfThen(Result = '', '', ',') + vItem.Name + '<' + vItem.ParentName;
end;

{ 1.61 FRAME2 commit 2: schema-7 placement cells of a grid column and the DL_GRID_CONTAINERS rows of a view. }
procedure TestSlice2;
{$I Schema8Pins.inc}

var
  vConn, vOld: TFDConnection;
  vBand, vChild, vGroup: TFrGridContainer;
  vCol, vPlain: TFrGridColumnInfo;
  vItems: TArray<TFrGridContainer>;
  vCols: TArray<TFrGridColumnInfo>;
begin
  Check('K1 band container names', (FrBandContainerName(0) = 'Band0') and (FrBandContainerName(12) = 'Band12') and
    (RaisedClass(procedure begin FrBandContainerName(-1) end) = 'EFrGridModelError'));
  vConn := NewRepo(REPO_SCHEMA_VERSION);
  try
    vBand := Band('bvOrders', 'Band0', 0, '');
    vBand.Caption := 'Order';
    vBand.Width := 200;
    vBand.Properties := 'FixedKind=fkLeft';
    vChild := Band('bvOrders', 'Band1', 0, 'Band0');
    vGroup := Default(TFrGridContainer);
    vGroup.FormName := FORM;
    vGroup.ViewName := 'lvOrders';
    vGroup.Name := 'lvOrdersGroup_Root';
    vGroup.Kind := fckGroup;
    SaveGridContainers(vConn, FORM, 'lvOrders', [vGroup]);
    SaveGridContainers(vConn, FORM, 'bvOrders', [vChild, vBand]);
    vItems := LoadGridContainers(vConn, FORM, 'BVORDERS');
    Check('K2 containers round trip, roots first, view name case-insensitive', ContainerKeys(vItems) = 'Band0<,Band1<Band0',
      ContainerKeys(vItems));
    Check('K3 every cell of the root band comes back; unstated cells read as ''''/0', (Length(vItems) = 2) and
      (vItems[0].Kind = fckBand) and (vItems[0].Caption = 'Order') and (vItems[0].Width = 200) and
      (vItems[0].Properties = 'FixedKind=fkLeft') and (vItems[1].Caption = '') and (vItems[1].Width = 0) and
      (vItems[0].FormName = FORM) and (vItems[0].ViewName = 'bvOrders'));
    Check('K4 unstated cells are stored NULL', (vConn.ExecSQLScalar('SELECT COUNT(*) FROM "DL_GRID_CONTAINERS" WHERE ' +
      '"CONTAINER_NAME" = ''Band1'' AND "PARENT_NAME" = ''Band0'' AND "CAPTION" IS NULL AND "WIDTH" IS NULL AND ' +
      '"PROPERTIES" IS NULL') = 1) and (vConn.ExecSQLScalar('SELECT "PARENT_NAME" IS NULL FROM "DL_GRID_CONTAINERS" WHERE ' +
      '"CONTAINER_NAME" = ''Band0''') = 1));
    vItems := LoadGridContainers(vConn, FORM, 'lvOrders');
    Check('K5 a layout group: kind group, the other view untouched', (Length(vItems) = 1) and (vItems[0].Kind = fckGroup));
    SaveGridContainers(vConn, FORM, 'bvOrders', [vBand]);
    Check('K6 a save replaces the view''s rows only', (ContainerKeys(LoadGridContainers(vConn, FORM, 'bvOrders')) = 'Band0<') and
      (Length(LoadGridContainers(vConn, FORM, 'lvOrders')) = 1));
    Check('K7 refused: another view, a name twice, an empty name, an unknown parent; nothing written',
      (RaisedClass(procedure begin SaveGridContainers(vConn, FORM, 'bvOther', [vBand]) end) = 'EFrGridModelError') and
      (RaisedClass(procedure begin SaveGridContainers(vConn, FORM, 'bvOrders', [vBand, vBand]) end) = 'EFrGridModelError') and
      (RaisedClass(procedure begin SaveGridContainers(vConn, FORM, 'bvOrders', [Band('bvOrders', '', 0, '')]) end) =
        'EFrGridModelError') and
      (RaisedClass(procedure begin SaveGridContainers(vConn, FORM, 'bvOrders', [Band('bvOrders', 'Band2', 0, 'Band9')]) end) =
        'EFrGridModelError') and (ContainerKeys(LoadGridContainers(vConn, FORM, 'bvOrders')) = 'Band0<'));
    vConn.ExecSQL('UPDATE "DL_GRID_CONTAINERS" SET "CONTAINER_KIND" = ''card'' WHERE "VIEW_NAME" = ''lvOrders''');
    Check('K8 an unknown CONTAINER_KIND raises on load', RaisedClass(procedure begin LoadGridContainers(vConn, FORM, 'lvOrders') end) =
      'EFrGridModelError');
    vCol := GridCol('bvOrders', 'bvOrdersQTY', 'QTY', 0);
    vCol.ViewClass := fgvCxGridDBBandedTableView;
    vCol.ContainerName := 'Band0';
    vCol.RowIndex := 1;
    vCol.ColIndex := 2;
    vCol.Layout := 'Position.LineCount=2';
    vPlain := GridCol(VIEW_A, 'tvOrdersQTY', 'QTY', 0);
    vPlain.RowIndex := 3;
    vPlain.ColIndex := 4;
    SaveGridView(vConn, FORM, 'bvOrders', [vCol]);
    SaveGridView(vConn, FORM, VIEW_A, [vPlain]);
    vCols := LoadGridColumns(vConn, FORM, 'bvOrders');
    Check('P1 a banded column keeps class, container, row, col and layout', (Length(vCols) = 1) and
      (vCols[0].ViewClass = fgvCxGridDBBandedTableView) and (vCols[0].ContainerName = 'Band0') and (vCols[0].RowIndex = 1) and
      (vCols[0].ColIndex = 2) and (vCols[0].Layout = 'Position.LineCount=2'));
    Check('P2 a column with no container stores NULL in all four placement cells (row / col ignored)',
      vConn.ExecSQLScalar('SELECT COUNT(*) FROM "DL_GRID_COLUMNS" WHERE "COLUMN_NAME" = ''tvOrdersQTY'' AND ' +
      '"CONTAINER_NAME" IS NULL AND "ROW_INDEX" IS NULL AND "COL_INDEX" IS NULL AND "LAYOUT" IS NULL') = 1);
    vCols := LoadGridColumns(vConn, FORM, VIEW_A);
    Check('P3 and reads back as '''' / 0 / 0 / ''''', (Length(vCols) = 1) and (vCols[0].ContainerName = '') and
      (vCols[0].RowIndex = 0) and (vCols[0].ColIndex = 0) and (vCols[0].Layout = ''));
  finally
    vConn.Free;
  end;
  vOld := NewRepo(6);
  try
    SaveGridView(vOld, FORM, VIEW_A, [GridCol(VIEW_A, 'tvOrdersID', 'ID', 0)]);
    Check('P4 schema 6: columns without placement still save and load', Length(LoadGridColumns(vOld, FORM, VIEW_A)) = 1);
    Check('P5 schema 6: a column with a container is refused (it would lose the placement)',
      RaisedClass(procedure begin SaveGridView(vOld, FORM, 'bvOrders', [vCol]) end) = 'EFrGridModelError');
    Check('P6 schema 6: the container functions refuse (run repo migrate)',
      (RaisedClass(procedure begin LoadGridContainers(vOld, FORM, 'bvOrders') end) = 'EFrGridModelError') and
      (RaisedClass(procedure begin SaveGridContainers(vOld, FORM, 'bvOrders', []) end) = 'EFrGridModelError'));
  finally
    vOld.Free;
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
  GDir := TPath.Combine(TPath.GetTempPath, 'drag-lint-v160-gridmodel-' + IntToStr(GetCurrentProcessId));
  TDirectory.CreateDirectory(GDir);
  try
    Run('schema', TestSchema);
    Run('migrate', TestMigrate);
    Run('names', TestNames);
    Run('grid columns', TestGridColumns);
    Run('unbound', TestUnbound);
    Run('backup', TestBackup);
    Run('slice 2', TestSlice2);
  finally
    TDirectory.Delete(GDir, True);
  end;
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then
    ExitCode := 1;
end.
