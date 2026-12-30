program GridReadTests;

{$APPTYPE CONSOLE}

{ drag-lint 1.60 lane FR-READ -- console tests for `repo read-grid` below the CLI: the DFM reader
  (DRagLint.FieldRepo.GridRead) and the repository plan / apply (DRagLint.FieldRepo.GridReadPlan), contract
  C:\TEMP\claude\lanes\v160\CONTRACTS.md section 4. Fixture: tests\fieldrepo\gridread\uGridRead.dfm (one TcxGrid with a
  table view and a banded view, one TDBGrid). Repositories under %TEMP% only.
  Output: one PASS / FAIL line per check, then "SUMMARY pass=N fail=M". Exit code 0 only when fail=0. }

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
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
  DRagLint.FieldRepo.ChangeSet in '..\..\src\sql\DRagLint.FieldRepo.ChangeSet.pas',
  DRagLint.Core.PageHint in '..\..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FormText in '..\..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.FieldRepo.DfmWrite in '..\..\src\sql\DRagLint.FieldRepo.DfmWrite.pas',
  DRagLint.FieldRepo.GridModel in '..\..\src\sql\DRagLint.FieldRepo.GridModel.pas',
  DRagLint.FieldRepo.GridRead in '..\..\src\sql\DRagLint.FieldRepo.GridRead.pas',
  DRagLint.FieldRepo.GridReadPlan in '..\..\src\sql\DRagLint.FieldRepo.GridReadPlan.pas',
  DRagLint.FieldRepo.GridColumnEvents in '..\..\src\sql\DRagLint.FieldRepo.GridColumnEvents.pas',
  DRagLint.FieldRepo.DatasetEvents in '..\..\src\sql\DRagLint.FieldRepo.DatasetEvents.pas',
  DRagLint.FieldRepo.GridViewEvents in '..\..\src\sql\DRagLint.FieldRepo.GridViewEvents.pas';

const
  FORM = 'frmGridRead';
  VIEW = 'tvOrders';
  GRID = 'DBGrid1';
  TABLE = 'ORDERS';
  DATASET = 'memOrders';

var
  GPass: Integer = 0;
  GFail: Integer = 0;
  GDir: string;
  GFixture: string;
  GViewsFixture: string;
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

function NewRepo(pVersion: Integer): TFDConnection;
var
  vPath: string;
begin
  Inc(GSeq);
  vPath := TPath.Combine(GDir, 'r' + IntToStr(GSeq) + '.dlrepo');
  CreateRepository(vPath, pVersion);
  Result := OpenRepository(vPath, False);
end;

function FixtureBytes: TBytes;
begin
  Result := TFile.ReadAllBytes(GFixture);
end;

function ReadAll(const pView: string = ''): TFrGridReadForm;
begin
  Result := ReadGridForm(FixtureBytes, GFixture, pView);
end;

function Tables: TArray<TFrDatasetTable>;
begin
  SetLength(Result, 1);
  Result[0].Dataset := DATASET;
  Result[0].TableName := TABLE;
end;

function FindView(const pForm: TFrGridReadForm; const pName: string; out pView: TFrGridReadView): Boolean;
var
  vView: TFrGridReadView;
begin
  pView := Default(TFrGridReadView);
  for vView in pForm.Views do
    if SameText(vView.ViewName, pName) then
    begin
      pView := vView;
      Exit(True);
    end;
  Result := False;
end;

function CountOp(const pPlan: TFrGridReadPlan; pOp: TFrChangeOp; const pTargetStart: string): Integer;
var
  vChange: TFrChange;
begin
  Result := 0;
  for vChange in pPlan.ChangeSet.Changes do
    if (vChange.Op = pOp) and vChange.Target.StartsWith(pTargetStart) then
      Inc(Result);
end;

procedure TestReadAll;
var
  vForm: TFrGridReadForm;
  vView: TFrGridReadView;
  vQty, vStatus, vImg, vNote: TFrGridColumnInfo;
begin
  vForm := ReadAll;
  Check('R1 form name', vForm.FormName = FORM, vForm.FormName);
  Check('R1 three views (table view, banded view, TDBGrid; 1.61 reads banded)', Length(vForm.Views) = 3,
    IntToStr(Length(vForm.Views)));
  Check('R1 no warning', vForm.Warnings = nil, string.Join(' | ', vForm.Warnings));
  Check('R2 tvOrders read', FindView(vForm, VIEW, vView));
  Check('R2 tvOrders class', vView.ViewClass = fgvCxGridDBTableView);
  Check('R2 dataset via data source', (vView.DataSource = 'dsOrders') and (vView.Dataset = DATASET),
    vView.DataSource + '/' + vView.Dataset);
  Check('R2 dataset fields', string.Join(',', vView.DatasetFields) = 'ID,QTY,NOTE', string.Join(',', vView.DatasetFields));
  Check('R2 four columns', Length(vView.Columns) = 4, IntToStr(Length(vView.Columns)));
  if Length(vView.Columns) <> 4 then
    Exit;
  vQty := vView.Columns[0];
  vNote := vView.Columns[1];
  vStatus := vView.Columns[2];
  vImg := vView.Columns[3];
  Check('R2 order and names', (vQty.Column.ColumnName = 'tvOrdersQTY') and (vNote.Column.ColumnName = 'tvOrdersNOTE') and
    (vStatus.Column.ColumnName = 'tvOrdersSTATUS') and (vImg.Column.ColumnName = 'tvOrdersIMG'));
  Check('R2 index', (vQty.Column.ColumnIndex = 0) and (vImg.Column.ColumnIndex = 3));
  Check('R2 form / view on column', (vQty.Column.FormName = FORM) and (vQty.Column.ViewName = VIEW));
  Check('R2 QTY field caption width', (vQty.Column.FieldName = 'QTY') and (vQty.Caption = 'Qty') and (vQty.Width = 64),
    vQty.Column.FieldName + '/' + vQty.Caption + '/' + IntToStr(vQty.Width));
  Check('R2 QTY editor class', vQty.Column.PropertiesClassName = 'TcxCalcEditProperties', vQty.Column.PropertiesClassName);
  Check('R2 QTY properties text', vQty.Column.Properties = 'Properties.DisplayFormat = ''0.00''' + sLineBreak +
    'Properties.OnChange = tvOrdersQTYPropertiesChange', vQty.Column.Properties);
  Check('R2 QTY events in DFM order', EncodeColumnEvents(vQty.Events) = 'Properties.OnChange=tvOrdersQTYPropertiesChange' +
    sLineBreak + 'OnGetDisplayText=tvOrdersQTYGetDisplayText', EncodeColumnEvents(vQty.Events));
  Check('R2 QTY bound', not vQty.IsUnbound);
  Check('R2 NOTE no caption, no width', (vNote.Caption = '') and (vNote.Width = 0) and (vNote.Events = nil));
  Check('R3 STATUS unbound text', vStatus.UnboundKind = fukText, FrUnboundKindName(vStatus.UnboundKind));
  Check('R3 STATUS entry name', vStatus.Column.FieldName = 'STATUS', vStatus.Column.FieldName);
  Check('R3 IMG unbound graphic', vImg.UnboundKind = fukGraphic, FrUnboundKindName(vImg.UnboundKind));
  Check('R3 IMG entry name = its field', vImg.Column.FieldName = 'IMG', vImg.Column.FieldName);
  Check('R4 TDBGrid read', FindView(vForm, GRID, vView));
  Check('R4 TDBGrid class and dataset', (vView.ViewClass = fgvDBGrid) and (vView.Dataset = DATASET));
  Check('R4 TDBGrid two columns', Length(vView.Columns) = 2, IntToStr(Length(vView.Columns)));
  if Length(vView.Columns) <> 2 then
    Exit;
  Check('R4 Columns[0]', (vView.Columns[0].Column.ColumnName = 'Columns[0]') and (vView.Columns[0].Column.FieldName = 'ID')
    and (vView.Columns[0].Caption = 'Id') and (vView.Columns[0].Width = 40), vView.Columns[0].Column.ColumnName);
  Check('R4 Columns[1] two-line title', vView.Columns[1].Caption =
    'A note title long enough for the IDE to write it on two lines, really', vView.Columns[1].Caption);
  Check('R4 TDBGrid has no editor', (vView.Columns[0].Column.PropertiesClassName = '') and
    (vView.Columns[0].Column.Properties = ''));
end;

procedure TestReadOne;
var
  vForm: TFrGridReadForm;
begin
  vForm := ReadAll(VIEW);
  Check('R5 --from one view', (Length(vForm.Views) = 1) and (vForm.Views[0].ViewName = VIEW));
  vForm := ReadAll('dbgrid1');
  Check('R5 --from is case-insensitive', (Length(vForm.Views) = 1) and (vForm.Views[0].ViewName = GRID));
  Check('R5 --from a banded view read (1.61)', Length(ReadAll('tvBanded').Views) = 1);
  Check('R5 --from a missing view refused', RaisedClass(procedure begin ReadAll('tvNope') end) = 'EFrGridReadError');
  Check('R5 --from a non-view refused', RaisedClass(procedure begin ReadAll('dsOrders') end) = 'EFrGridReadError');
end;

procedure TestPlanApply;
var
  vConn: TFDConnection;
  vPlan, vAgain: TFrGridReadPlan;
  vCols: TArray<TFrGridColumnInfo>;
  vEntries: TArray<TFrUnboundEntry>;
  vChange: TFrChange;
begin
  vConn := NewRepo(REPO_SCHEMA_VERSION);
  try
    vPlan := PlanGridRead(vConn, ReadAll, Tables);
    Check('P1 direction', vPlan.ChangeSet.Direction = fdDfmToRepo);
    Check('P1 seven column inserts', CountOp(vPlan, fcoInsert, 'DL_GRID_COLUMNS ') = 7, IntToStr(Length(vPlan.ChangeSet.Changes)));
    Check('P1 one band insert', CountOp(vPlan, fcoInsert, 'DL_GRID_CONTAINERS frmGridRead|tvBanded|Band0') = 1);
    Check('P1 two unbound entry inserts', CountOp(vPlan, fcoInsert, 'DL_FIELDS_INFO ORDERS|') = 2);
    Check('P1 nothing else', Length(vPlan.ChangeSet.Changes) = 10, IntToStr(Length(vPlan.ChangeSet.Changes)));
    Check('P1 target form', (Length(vPlan.ChangeSet.Changes) > 0) and
      (vPlan.ChangeSet.Changes[High(vPlan.ChangeSet.Changes)].Target = 'DL_GRID_COLUMNS frmGridRead|DBGrid1|Columns[1]'),
      vPlan.ChangeSet.Changes[High(vPlan.ChangeSet.Changes)].Target);
    Check('P1 all checked', Length(GridReadDefaultChanges(vPlan)) = 10);
    Check('P1 plan id 16 hex', Length(vPlan.PlanId) = 16, vPlan.PlanId);
    Check('P1 table on view', vPlan.Form.Views[0].TableName = TABLE);
    Check('P2 apply count', ApplyGridRead(vConn, vPlan, GridReadDefaultChanges(vPlan)) = 10);
    vCols := LoadGridColumns(vConn, FORM, VIEW);
    Check('P2 four stored columns', Length(vCols) = 4, IntToStr(Length(vCols)));
    if Length(vCols) = 4 then
    begin
      Check('P2 QTY cells', (vCols[0].Caption = 'Qty') and (vCols[0].Width = 64) and (vCols[0].Column.TableName = TABLE)
        and (vCols[0].Column.PropertiesClassName = 'TcxCalcEditProperties') and (Length(vCols[0].Events) = 2));
      Check('P2 STATUS stored as text entry', (vCols[2].Column.FieldName = 'STATUS') and (vCols[2].UnboundKind = fukText),
        FrUnboundKindName(vCols[2].UnboundKind));
      Check('P2 IMG stored as graphic entry', vCols[3].UnboundKind = fukGraphic, FrUnboundKindName(vCols[3].UnboundKind));
    end;
    vCols := LoadGridColumns(vConn, FORM, GRID);
    Check('P2 TDBGrid stored', (Length(vCols) = 2) and (vCols[0].ViewClass = fgvDBGrid));
    vEntries := LoadUnboundEntries(vConn, TABLE);
    Check('P2 two entries', Length(vEntries) = 2, IntToStr(Length(vEntries)));
    if Length(vEntries) = 2 then
      Check('P2 entry cells', (vEntries[0].EntryName = 'STATUS') and (vEntries[0].Kind = fukText) and
        (vEntries[0].Caption = 'Status') and (vEntries[0].Width = 40) and (vEntries[1].Kind = fukGraphic));
    vAgain := PlanGridRead(vConn, ReadAll, Tables);
    Check('P3 second read: no change', Length(vAgain.ChangeSet.Changes) = 0, IntToStr(Length(vAgain.ChangeSet.Changes)));
    Check('P3 plan id differs from the first', vAgain.PlanId <> vPlan.PlanId);
    vAgain := PlanGridRead(vConn, ReadGridForm(TEncoding.ASCII.GetBytes(TEncoding.ASCII.GetString(FixtureBytes).Replace(
      'Width = 64', 'Width = 80')), GFixture, VIEW), Tables);
    Check('P4 one width update', (Length(vAgain.ChangeSet.Changes) = 1) and (vAgain.ChangeSet.Changes[0].Op = fcoUpdate),
      IntToStr(Length(vAgain.ChangeSet.Changes)));
    if Length(vAgain.ChangeSet.Changes) = 1 then
    begin
      vChange := vAgain.ChangeSet.Changes[0];
      Check('P4 cell WIDTH 64 -> 80', (vChange.Prop = 'WIDTH') and (vChange.OldValue = '64') and (vChange.NewValue = '80'),
        vChange.Prop + ' ' + vChange.OldValue + ' -> ' + vChange.NewValue);
      Check('P4 apply the update', ApplyGridRead(vConn, vAgain, GridReadDefaultChanges(vAgain)) = 1);
      vCols := LoadGridColumns(vConn, FORM, VIEW);
      Check('P4 stored width 80, other columns kept', (Length(vCols) = 4) and (vCols[0].Width = 80) and
        (vCols[2].Caption = 'Status'));
    end;
    vAgain := PlanGridRead(vConn, ReadGridForm(TEncoding.ASCII.GetBytes(TEncoding.ASCII.GetString(FixtureBytes).Replace(
      'object tvOrdersNOTE: TcxGridDBColumn' + sLineBreak + '        DataBinding.FieldName = ''NOTE''' + sLineBreak +
      '      end' + sLineBreak, '').Replace('Width = 64', 'Width = 80')), GFixture, VIEW), Tables);
    Check('P5 a gone column is an unchecked delete', (CountOp(vAgain, fcoDelete, 'DL_GRID_COLUMNS frmGridRead|tvOrders|tvOrdersNOTE') = 1)
      and (Length(GridReadDefaultChanges(vAgain)) = Length(vAgain.ChangeSet.Changes) - 1));
  finally
    vConn.Free;
  end;
end;

procedure TestSelect;
var
  vConn: TFDConnection;
  vPlan: TFrGridReadPlan;
  vChosen: TArray<TFrChange>;
begin
  vConn := NewRepo(REPO_SCHEMA_VERSION);
  try
    vPlan := PlanGridRead(vConn, ReadAll(VIEW), Tables);
    Check('S1 no plan line refused', RaisedClass(procedure begin SelectGridRead(vPlan, ['1']) end) = 'EFrChangeSetError');
    Check('S1 other plan refused', RaisedClass(procedure begin SelectGridRead(vPlan, ['# plan 0123456789abcdef', '1']) end)
      = 'EFrChangeSetError');
    vChosen := SelectGridRead(vPlan, ['# plan ' + vPlan.PlanId, '2']);
    Check('S2 one id selected', (Length(vChosen) = 1) and (vChosen[0].Id = 2));
    ApplyGridRead(vConn, vPlan, vChosen);
    Check('S2 only that column stored', Length(LoadGridColumns(vConn, FORM, VIEW)) = 1);
  finally
    vConn.Free;
  end;
end;

procedure TestRepoDecides;
var
  vConn: TFDConnection;
  vPlan: TFrGridReadPlan;
  vText: string;
begin
  vConn := NewRepo(REPO_SCHEMA_VERSION);
  try
    vConn.ExecSQL('INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND") VALUES (''ORDERS'', ''QTY'', 1)');
    vConn.ExecSQL('INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND") VALUES (''ORDERS'', ''NOTE'', 1)');
    { the dataset without persistent fields: the repository says which fields exist }
    vText := TEncoding.ASCII.GetString(FixtureBytes);
    vText := vText.Substring(0, vText.IndexOf('    object memOrdersID')) + '  end' + sLineBreak + 'end' + sLineBreak;
    vPlan := PlanGridRead(vConn, ReadGridForm(TEncoding.ASCII.GetBytes(vText), GFixture, VIEW), Tables);
    Check('D1 no dataset fields in the DFM', vPlan.Form.Views[0].DatasetFields = nil);
    Check('D1 IMG unbound by the repository', vPlan.Form.Views[0].Columns[3].UnboundKind = fukGraphic);
    Check('D1 QTY bound by the repository', not vPlan.Form.Views[0].Columns[0].IsUnbound);
    Check('D1 one entry insert (IMG; STATUS too)', CountOp(vPlan, fcoInsert, 'DL_FIELDS_INFO ORDERS|') = 2);
    vPlan := PlanGridRead(vConn, ReadAll(VIEW), nil);
    Check('D2 no table: no entry insert', CountOp(vPlan, fcoInsert, 'DL_FIELDS_INFO') = 0);
    Check('D2 no table: warned', Length(vPlan.Warnings) = 2, string.Join(' | ', vPlan.Warnings));
  finally
    vConn.Free;
  end;
  vConn := NewRepo(REPO_SCHEMA_VERSION_GRID - 1);
  try
    Check('D3 schema 5 refused', RaisedClass(procedure begin PlanGridRead(vConn, ReadAll(VIEW), Tables) end) = 'EFrGridModelError');
  finally
    vConn.Free;
  end;
end;

{ 1.61 FR2-VIEWS: banded and layout views (fixture gridread\uGridViews.dfm). }
function ViewsBytes: TBytes;
begin
  Result := TFile.ReadAllBytes(GViewsFixture);
end;

function ViewsText: string;
begin
  Result := TEncoding.ASCII.GetString(ViewsBytes);
end;

function ReadViews(const pText: string = ''; const pView: string = ''): TFrGridReadForm;
begin
  Result := ReadGridForm(if pText = '' then ViewsBytes else TEncoding.ASCII.GetBytes(pText), GViewsFixture, pView);
end;

function ContainerText(const pC: TFrGridContainer): string;
begin
  Result := Format('%s|%d|%d|%s|%s|%d|%s', [pC.Name, Ord(pC.Kind), pC.Index, pC.ParentName, pC.Caption, pC.Width,
    pC.Properties.Replace(sLineBreak, '\n')]);
end;

function PlacementText(const pC: TFrGridColumnInfo): string;
begin
  Result := Format('%s|%d|%d|%s', [pC.ContainerName, pC.RowIndex, pC.ColIndex, pC.Layout.Replace(sLineBreak, '\n')]);
end;

procedure TestBanded;
var
  vForm: TFrGridReadForm;
  vView: TFrGridReadView;
begin
  vForm := ReadViews;
  Check('B1 banded + layout read, no warning', (Length(vForm.Views) = 2) and (vForm.Warnings = nil),
    IntToStr(Length(vForm.Views)) + ' ' + string.Join(' | ', vForm.Warnings));
  Check('B1 bvOrders read', FindView(vForm, 'bvOrders', vView));
  Check('B1 banded class', vView.ViewClass = fgvCxGridDBBandedTableView);
  Check('B1 banded dataset', (vView.Dataset = DATASET) and (string.Join(',', vView.DatasetFields) = 'ID,QTY,NOTE'));
  Check('B2 three bands', Length(vView.Containers) = 3, IntToStr(Length(vView.Containers)));
  if Length(vView.Containers) = 3 then
  begin
    Check('B2 Band0', ContainerText(vView.Containers[0]) = 'Band0|0|0||Order|300|', ContainerText(vView.Containers[0]));
    Check('B2 Band1 other lines in PROPERTIES', ContainerText(vView.Containers[1]) = 'Band1|0|1||Amounts|0|Options.Moving = False',
      ContainerText(vView.Containers[1]));
    Check('B2 Band2 child of Band1', ContainerText(vView.Containers[2]) = 'Band2|0|2|Band1|Detail|0|Position.ColIndex = 0',
      ContainerText(vView.Containers[2]));
    Check('B2 form / view on band', (vView.Containers[0].FormName = 'frmGridViews') and
      (vView.Containers[0].ViewName = 'bvOrders'));
  end;
  Check('B3 three banded columns', Length(vView.Columns) = 3, IntToStr(Length(vView.Columns)));
  if Length(vView.Columns) <> 3 then
    Exit;
  Check('B3 ID placement', PlacementText(vView.Columns[0]) = 'Band0|0|0|', PlacementText(vView.Columns[0]));
  Check('B3 ID cells', (vView.Columns[0].Caption = 'Id') and (vView.Columns[0].Width = 40) and
    (vView.Columns[0].ViewClass = fgvCxGridDBBandedTableView) and not vView.Columns[0].IsUnbound);
  Check('B3 QTY placement + LineCount in LAYOUT', PlacementText(vView.Columns[1]) = 'Band2|0|1|Position.LineCount = 2',
    PlacementText(vView.Columns[1]));
  Check('B3 QTY editor', (vView.Columns[1].Column.PropertiesClassName = 'TcxCalcEditProperties') and
    (vView.Columns[1].Column.Properties = 'Properties.DisplayFormat = ''0.00'''), vView.Columns[1].Column.Properties);
  Check('B3 NOTE row 1', PlacementText(vView.Columns[2]) = 'Band0|1|0|', PlacementText(vView.Columns[2]));
  Check('B3 NOTE event', EncodeColumnEvents(vView.Columns[2].Events) = 'OnGetCellHint=bvOrdersNOTEGetCellHint',
    EncodeColumnEvents(vView.Columns[2].Events));
  { negative control: a table view keeps no placement and no container }
  vForm := ReadAll(VIEW);
  Check('B4 table view: no container, no placement', (vForm.Views[0].Containers = nil) and
    (PlacementText(vForm.Views[0].Columns[0]) = '|0|0|'), PlacementText(vForm.Views[0].Columns[0]));
  vForm := ReadViews('', 'BVORDERS');
  Check('B5 --from a banded view', (Length(vForm.Views) = 1) and (vForm.Views[0].ViewName = 'bvOrders'));
end;

procedure TestLayout;
var
  vForm: TFrGridReadForm;
  vView: TFrGridReadView;
begin
  vForm := ReadViews('', 'lvOrders');
  Check('L1 layout view read', (Length(vForm.Views) = 1) and (vForm.Views[0].ViewClass = fgvCxGridDBLayoutView));
  if Length(vForm.Views) <> 1 then
    Exit;
  vView := vForm.Views[0];
  Check('L2 two groups', Length(vView.Containers) = 2, IntToStr(Length(vView.Containers)));
  if Length(vView.Containers) = 2 then
  begin
    Check('L2 root group', ContainerText(vView.Containers[0]) = 'lvOrdersGroup_Root|1|-1||Template Card|0|' +
      'AlignHorz = ahLeft\nAlignVert = avTop\nButtonOptions.Buttons = <>\nHidden = True\nShowBorder = False',
      ContainerText(vView.Containers[0]));
    Check('L2 child group', ContainerText(vView.Containers[1]) = 'lvOrdersGroup1|1|0|lvOrdersGroup_Root|Main|250|' +
      'ButtonOptions.Buttons = <>\nLayoutDirection = ldHorizontal', ContainerText(vView.Containers[1]));
  end;
  Check('L3 three items (groups and layout items are not columns)', Length(vView.Columns) = 3, IntToStr(Length(vView.Columns)));
  if Length(vView.Columns) <> 3 then
    Exit;
  Check('L3 ID hidden item: no group', PlacementText(vView.Columns[0]) = '|0|0|LayoutItem = lvOrdersLayoutItem1\nIndex = -1',
    PlacementText(vView.Columns[0]));
  Check('L3 QTY in Group1', PlacementText(vView.Columns[1]) = 'lvOrdersGroup1|0|0|LayoutItem = lvOrdersLayoutItem2\n' +
    'AlignHorz = ahClient\nSizeOptions.Width = 120\nIndex = 0', PlacementText(vView.Columns[1]));
  Check('L3 QTY caption + editor', (vView.Columns[1].Caption = 'Quantity') and (vView.Columns[1].Column.FieldName = 'QTY')
    and (vView.Columns[1].Column.PropertiesClassName = 'TcxCalcEditProperties'));
  Check('L3 NOTE in root', PlacementText(vView.Columns[2]) = 'lvOrdersGroup_Root|0|0|LayoutItem = lvOrdersLayoutItem3\nIndex = 1',
    PlacementText(vView.Columns[2]));
  { REVFIX-161: an auto-created group (the IDE streams TdxLayoutAutoCreatedGroup) is a container too, so a group or item
    under it keeps a parent the repository has a row for. }
  vForm := ReadViews(ViewsText.Replace('      object lvOrdersGroup1: TdxLayoutGroup' + sLineBreak +
    '        Parent = lvOrdersGroup_Root', '      object lvOrdersAuto1: TdxLayoutAutoCreatedGroup' + sLineBreak +
    '        Parent = lvOrdersGroup_Root' + sLineBreak + '        AlignVert = avTop' + sLineBreak + '        Index = 0' + sLineBreak +
    '        AutoCreated = True' + sLineBreak + '      end' + sLineBreak + '      object lvOrdersGroup1: TdxLayoutGroup' + sLineBreak +
    '        Parent = lvOrdersAuto1'), 'lvOrders');
  Check('L4 REVFIX: an auto-created group is read as a container, the group under it keeps it as parent',
    (Length(vForm.Views) = 1) and (Length(vForm.Views[0].Containers) = 3)
    and (vForm.Views[0].Containers[1].Name = 'lvOrdersAuto1') and (vForm.Views[0].Containers[1].ParentName = 'lvOrdersGroup_Root')
    and (vForm.Views[0].Containers[2].ParentName = 'lvOrdersAuto1'),
    if Length(vForm.Views) = 1 then IntToStr(Length(vForm.Views[0].Containers)) else 'no view');
  { REV-FR 1.63: the IDE streams an auto-created group WITHOUT an AutoCreated line (the class is the only marker; seen in
    VBCM ContactsGridView.dfm, MSTST TestAssist.Main.dfm). read-grid stores the marker line write-grid keys on, so the
    group is written back as a TdxLayoutAutoCreatedGroup and not as a bordered TdxLayoutGroup. }
  vForm := ReadViews(ViewsText.Replace('      object lvOrdersGroup1: TdxLayoutGroup' + sLineBreak +
    '        Parent = lvOrdersGroup_Root', '      object lvOrdersAuto1: TdxLayoutAutoCreatedGroup' + sLineBreak +
    '        Parent = lvOrdersGroup_Root' + sLineBreak + '        LayoutDirection = ldHorizontal' + sLineBreak +
    '        Index = 0' + sLineBreak + '      end' + sLineBreak + '      object lvOrdersGroup1: TdxLayoutGroup' + sLineBreak +
    '        Parent = lvOrdersAuto1'), 'lvOrders');
  Check('L5 REV-FR: an auto-created group streamed without an AutoCreated line is stored with one',
    (Length(vForm.Views) = 1) and (Length(vForm.Views[0].Containers) = 3)
    and (ContainerText(vForm.Views[0].Containers[1]) = 'lvOrdersAuto1|1|0|lvOrdersGroup_Root||0|'
      + 'LayoutDirection = ldHorizontal\nAutoCreated = True'),
    if (Length(vForm.Views) = 1) and (Length(vForm.Views[0].Containers) = 3)
      then ContainerText(vForm.Views[0].Containers[1]) else 'no view');
end;

{ REVFIX-161: a form whose layout view nests a group under an auto-created group is read AND stored -- before, the group
  named a parent no container row had, SaveGridContainers raised and ApplyGridRead rolled the whole form back. }
procedure TestAutoGroupApply;
var
  vConn: TFDConnection;
  vPlan: TFrGridReadPlan;
  vText: string;
begin
  vText := ViewsText.Replace('      object lvOrdersGroup1: TdxLayoutGroup' + sLineBreak + '        Parent = lvOrdersGroup_Root',
    '      object lvOrdersAuto1: TdxLayoutAutoCreatedGroup' + sLineBreak + '        Parent = lvOrdersGroup_Root' + sLineBreak +
    '        Index = 0' + sLineBreak + '        AutoCreated = True' + sLineBreak + '      end' + sLineBreak +
    '      object lvOrdersGroup1: TdxLayoutGroup' + sLineBreak + '        Parent = lvOrdersAuto1');
  vConn := NewRepo(REPO_SCHEMA_VERSION);
  try
    vPlan := PlanGridRead(vConn, ReadViews(vText, 'lvOrders'), Tables);
    Check('A1 REVFIX: plan + apply of a view with an auto-created group stores its three groups',
      (ApplyGridRead(vConn, vPlan, GridReadDefaultChanges(vPlan)) > 0)
      and (Length(LoadGridContainers(vConn, 'frmGridViews', 'lvOrders')) = 3),
      IntToStr(Length(LoadGridContainers(vConn, 'frmGridViews', 'lvOrders'))));
  finally
    vConn.Free;
  end;
end;

procedure TestViewsPlanApply;var
  vConn: TFDConnection;
  vPlan, vAgain: TFrGridReadPlan;
  vCols: TArray<TFrGridColumnInfo>;
  vConts: TArray<TFrGridContainer>;
  vText: string;
begin
  vConn := NewRepo(REPO_SCHEMA_VERSION);
  try
    vPlan := PlanGridRead(vConn, ReadViews, Tables);
    Check('V1 six column inserts', CountOp(vPlan, fcoInsert, 'DL_GRID_COLUMNS frmGridViews|') = 6);
    Check('V1 five container inserts', CountOp(vPlan, fcoInsert, 'DL_GRID_CONTAINERS frmGridViews|') = 5);
    Check('V1 nothing else', Length(vPlan.ChangeSet.Changes) = 11, IntToStr(Length(vPlan.ChangeSet.Changes)));
    Check('V1 band target', CountOp(vPlan, fcoInsert, 'DL_GRID_CONTAINERS frmGridViews|bvOrders|Band2') = 1);
    Check('V2 apply', ApplyGridRead(vConn, vPlan, GridReadDefaultChanges(vPlan)) = 11);
    vConts := LoadGridContainers(vConn, 'frmGridViews', 'bvOrders');
    Check('V2 three bands stored', Length(vConts) = 3, IntToStr(Length(vConts)));
    if Length(vConts) = 3 then
      Check('V2 Band2 stored with parent', ContainerText(vConts[2]) = 'Band2|0|2|Band1|Detail|0|Position.ColIndex = 0',
        ContainerText(vConts[2]));
    Check('V2 two groups stored', Length(LoadGridContainers(vConn, 'frmGridViews', 'lvOrders')) = 2);
    vCols := LoadGridColumns(vConn, 'frmGridViews', 'bvOrders');
    Check('V2 banded placement stored', (Length(vCols) = 3) and (PlacementText(vCols[1]) = 'Band2|0|1|Position.LineCount = 2')
      and (vCols[1].ViewClass = fgvCxGridDBBandedTableView));
    vCols := LoadGridColumns(vConn, 'frmGridViews', 'lvOrders');
    Check('V2 layout placement stored', (Length(vCols) = 3) and (vCols[1].ContainerName = 'lvOrdersGroup1'));
    vAgain := PlanGridRead(vConn, ReadViews, Tables);
    Check('V3 second read: no change', Length(vAgain.ChangeSet.Changes) = 0, IntToStr(Length(vAgain.ChangeSet.Changes)));
    vText := ViewsText.Replace('Caption = ''Detail''', 'Caption = ''Details''').Replace(
      'Position.ColIndex = 0' + sLineBreak + '        Position.RowIndex = 1', 'Position.ColIndex = 0' + sLineBreak +
      '        Position.RowIndex = 2');
    vAgain := PlanGridRead(vConn, ReadViews(vText, 'bvOrders'), Tables);
    Check('V4 one container update + one placement update', Length(vAgain.ChangeSet.Changes) = 2,
      IntToStr(Length(vAgain.ChangeSet.Changes)));
    if Length(vAgain.ChangeSet.Changes) = 2 then
    begin
      Check('V4 CAPTION of Band2', (vAgain.ChangeSet.Changes[1].Target = 'DL_GRID_CONTAINERS frmGridViews|bvOrders|Band2') and
        (vAgain.ChangeSet.Changes[1].Prop = 'CAPTION') and (vAgain.ChangeSet.Changes[1].NewValue = 'Details'),
        vAgain.ChangeSet.Changes[1].Target + ' ' + vAgain.ChangeSet.Changes[1].Prop);
      Check('V4 ROW_INDEX 1 -> 2', (vAgain.ChangeSet.Changes[0].Prop = 'ROW_INDEX') and
        (vAgain.ChangeSet.Changes[0].OldValue = '1') and (vAgain.ChangeSet.Changes[0].NewValue = '2'),
        vAgain.ChangeSet.Changes[0].Prop);
      ApplyGridRead(vConn, vAgain, GridReadDefaultChanges(vAgain));
      vConts := LoadGridContainers(vConn, 'frmGridViews', 'bvOrders');
      Check('V4 applied', (Length(vConts) = 3) and (vConts[2].Caption = 'Details') and
        (LoadGridColumns(vConn, 'frmGridViews', 'bvOrders')[2].RowIndex = 2));
    end;
    { a band the DFM no longer has: an unchecked delete }
    vText := ViewsText.Replace('        end' + sLineBreak + '        item' + sLineBreak + '          Caption = ''Detail''' +
      sLineBreak + '          Position.BandIndex = 1' + sLineBreak + '          Position.ColIndex = 0' + sLineBreak +
      '        end>', '        end>').Replace('Position.BandIndex = 2', 'Position.BandIndex = 1');
    Check('V5 fixture edit took', not vText.Contains('Detail'));
    vAgain := PlanGridRead(vConn, ReadViews(vText, 'bvOrders'), Tables);
    Check('V5 gone band: unchecked delete', (CountOp(vAgain, fcoDelete, 'DL_GRID_CONTAINERS frmGridViews|bvOrders|Band2') = 1)
      and (Length(GridReadDefaultChanges(vAgain)) = Length(vAgain.ChangeSet.Changes) - 1),
      IntToStr(Length(vAgain.ChangeSet.Changes)));
  finally
    vConn.Free;
  end;
  vConn := NewRepo(REPO_SCHEMA_VERSION_SLICE2 - 1);
  try
    Check('V6 schema 6: a banded view refused', RaisedClass(procedure begin PlanGridRead(vConn, ReadViews('', 'bvOrders'),
      Tables) end) = 'EFrGridModelError');
    { negative control: schema 6 still reads a table view }
    Check('V6 schema 6: a table view still planned', Length(PlanGridRead(vConn, ReadAll(VIEW), Tables).ChangeSet.Changes) > 0);
  finally
    vConn.Free;
  end;
end;

{ 1.64 FR-TAILS: an FDGridProvider TFDGPGridTableView (fixture of run_v163_FR3WRITE) is read as a table view; its
  table is the TABLE= part of DescribeKey (no design-time dataset); stored as VIEW_CLASS TcxGridDBTableView, the
  class write-grid reads back for an FDGP view. }
procedure TestFdgp;
var
  vPath: string;
  vForm: TFrGridReadForm;
  vConn: TFDConnection;
  vPlan: TFrGridReadPlan;
  vCols: TArray<TFrGridColumnInfo>;
begin
  vPath := TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), '..\fixtures\fieldrepo\gridfdgp\uGridFdgp.dfm'));
  vForm := ReadGridForm(TFile.ReadAllBytes(vPath), vPath, '');
  Check('FG1 read all: the TFDGPGridTableView is read, no warning', (Length(vForm.Views) = 1) and (Length(vForm.Warnings) = 0),
    IntToStr(Length(vForm.Views)) + ' views, ' + string.Join('; ', vForm.Warnings));
  vForm := ReadGridForm(TFile.ReadAllBytes(vPath), vPath, 'fvOrders');
  Check('FG2 the named view: a table view, its TFDGPGridColumn bound to QTY with its editor and width',
    (Length(vForm.Views) = 1) and (vForm.Views[0].ViewClass = fgvCxGridDBTableView) and (Length(vForm.Views[0].Columns) = 1)
    and (vForm.Views[0].Columns[0].Column.ColumnName = 'fvOrdersQTY') and (vForm.Views[0].Columns[0].Column.FieldName = 'QTY')
    and (vForm.Views[0].Columns[0].UnboundKind = fukNone)
    and (vForm.Views[0].Columns[0].Column.PropertiesClassName = 'TcxSpinEditProperties')
    and (vForm.Views[0].Columns[0].Width = 64));
  vConn := NewRepo(REPO_SCHEMA_VERSION);
  try
    vPlan := PlanGridRead(vConn, vForm, nil);
    Check('FG3 the plan: the table from DescribeKey, one column insert', (vPlan.Form.Views[0].TableName = 'ORDERS')
      and (CountOp(vPlan, fcoInsert, 'DL_GRID_COLUMNS ') = 1), vPlan.Form.Views[0].TableName);
    ApplyGridRead(vConn, vPlan, GridReadDefaultChanges(vPlan));
    vCols := LoadGridColumns(vConn, 'frmFdgp', 'fvOrders');
    Check('FG4 stored: table ORDERS, VIEW_CLASS TcxGridDBTableView', (Length(vCols) = 1)
      and (vCols[0].Column.TableName = 'ORDERS') and (vCols[0].ViewClass = fgvCxGridDBTableView), IntToStr(Length(vCols)));
  finally
    vConn.Free;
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
  GFixture := TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), 'gridread\uGridRead.dfm'));
  GViewsFixture := TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), 'gridread\uGridViews.dfm'));
  GDir := TPath.Combine(TPath.GetTempPath, 'drag-lint-v160-gridread-' + IntToStr(GetCurrentProcessId));
  TDirectory.CreateDirectory(GDir);
  try
    Run('read all', TestReadAll);
    Run('read one', TestReadOne);
    Run('plan apply', TestPlanApply);
    Run('select', TestSelect);
    Run('repo decides', TestRepoDecides);
    Run('banded', TestBanded);
    Run('layout', TestLayout);
    Run('views plan apply', TestViewsPlanApply);
    Run('auto-created group apply', TestAutoGroupApply);
    Run('fdgp', TestFdgp);
  finally
    TDirectory.Delete(GDir, True);
  end;
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then
    ExitCode := 1;
end.
