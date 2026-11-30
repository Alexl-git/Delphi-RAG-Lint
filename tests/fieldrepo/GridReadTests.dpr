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
  DRagLint.FieldRepo.Schema in '..\..\src\sql\DRagLint.FieldRepo.Schema.pas',
  DRagLint.FieldRepo.Kinds in '..\..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.FieldRepo.ChangeSet in '..\..\src\sql\DRagLint.FieldRepo.ChangeSet.pas',
  DRagLint.FieldRepo.DfmWrite in '..\..\src\sql\DRagLint.FieldRepo.DfmWrite.pas',
  DRagLint.FieldRepo.GridModel in '..\..\src\sql\DRagLint.FieldRepo.GridModel.pas',
  DRagLint.FieldRepo.GridRead in '..\..\src\sql\DRagLint.FieldRepo.GridRead.pas',
  DRagLint.FieldRepo.GridReadPlan in '..\..\src\sql\DRagLint.FieldRepo.GridReadPlan.pas';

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
  Check('R1 two views (table view + TDBGrid; banded skipped)', Length(vForm.Views) = 2, IntToStr(Length(vForm.Views)));
  Check('R1 banded view warned', (Length(vForm.Warnings) = 1) and vForm.Warnings[0].Contains('tvBanded'),
    string.Join(' | ', vForm.Warnings));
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
  Check('R5 --from a banded view refused', RaisedClass(procedure begin ReadAll('tvBanded') end) = 'EFrGridReadError');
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
    Check('P1 six column inserts', CountOp(vPlan, fcoInsert, 'DL_GRID_COLUMNS ') = 6, IntToStr(Length(vPlan.ChangeSet.Changes)));
    Check('P1 two unbound entry inserts', CountOp(vPlan, fcoInsert, 'DL_FIELDS_INFO ORDERS|') = 2);
    Check('P1 nothing else', Length(vPlan.ChangeSet.Changes) = 8, IntToStr(Length(vPlan.ChangeSet.Changes)));
    Check('P1 target form', (Length(vPlan.ChangeSet.Changes) > 0) and
      (vPlan.ChangeSet.Changes[High(vPlan.ChangeSet.Changes)].Target = 'DL_GRID_COLUMNS frmGridRead|DBGrid1|Columns[1]'),
      vPlan.ChangeSet.Changes[High(vPlan.ChangeSet.Changes)].Target);
    Check('P1 all checked', Length(GridReadDefaultChanges(vPlan)) = 8);
    Check('P1 plan id 16 hex', Length(vPlan.PlanId) = 16, vPlan.PlanId);
    Check('P1 table on view', vPlan.Form.Views[0].TableName = TABLE);
    Check('P2 apply count', ApplyGridRead(vConn, vPlan, GridReadDefaultChanges(vPlan)) = 8);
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
  vConn := NewRepo(REPO_SCHEMA_VERSION - 1);
  try
    Check('D3 schema 5 refused', RaisedClass(procedure begin PlanGridRead(vConn, ReadAll(VIEW), Tables) end) = 'EFrGridModelError');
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
  GDir := TPath.Combine(TPath.GetTempPath, 'drag-lint-v160-gridread-' + IntToStr(GetCurrentProcessId));
  TDirectory.CreateDirectory(GDir);
  try
    Run('read all', TestReadAll);
    Run('read one', TestReadOne);
    Run('plan apply', TestPlanApply);
    Run('select', TestSelect);
    Run('repo decides', TestRepoDecides);
  finally
    TDirectory.Delete(GDir, True);
  end;
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then
    ExitCode := 1;
end.
