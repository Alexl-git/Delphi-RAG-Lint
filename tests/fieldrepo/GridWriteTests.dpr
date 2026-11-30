program GridWriteTests;

{ Self-contained console test runner (no DUnitX) for `repo write-grid` (drag-lint 1.60 lane FR-WRITE):
  DRagLint.FieldRepo.GridWrite on the bytes of tests\fixtures\fieldrepo\gridwrite (a table view with one column, a
  TDBGrid with one persistent column, a TDBGrid without any) and on a schema-6 repository made in TEMP. Every applied
  plan is compared byte for byte with the fixture plus the expected lines and is converted to a binary DFM by the
  RTL. One PASS/FAIL line per case, a summary line, exit code 1 on any failure.
  Usage: GridWriteTests.exe [fixture folder]
       | GridWriteTests.exe --apply DIR VIEW     (writes every change that is not blocked into DIR\uGridWrite.*)
       | GridWriteTests.exe --make-repo FILE     (the schema-6 repository of the fixture rows, for the CLI part) }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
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
  DRagLint.FieldRepo.ChangeSet in '..\..\src\sql\DRagLint.FieldRepo.ChangeSet.pas',
  DRagLint.FieldRepo.Kinds in '..\..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.FieldRepo.Schema in '..\..\src\sql\DRagLint.FieldRepo.Schema.pas',
  DRagLint.FieldRepo.DfmWrite in '..\..\src\sql\DRagLint.FieldRepo.DfmWrite.pas',
  DRagLint.FieldRepo.GridCopy in '..\..\src\sql\DRagLint.FieldRepo.GridCopy.pas',
  DRagLint.FieldRepo.GridModel in '..\..\src\sql\DRagLint.FieldRepo.GridModel.pas',
  DRagLint.FieldRepo.GridWrite in '..\..\src\sql\DRagLint.FieldRepo.GridWrite.pas';

const
  NL = #13#10;
  PLAN_ID_LENGTH = 16;
  ARG_SWITCH = 1;
  ARG_FIRST = 2;
  ARG_SECOND = 3;
  TV_NEW = 7;
  GRID_NEW = 5;
  GRID_BLOCKED = 2;
  DRAW_BODY = 'if {{QTY}}.AsInteger > 10 then' + NL + '  ACanvas.Font.Color := clRed;';
  TEXT_BODY = 'AText := ''<'' + AText + ''>'';';
  QTY_ANCHOR = '        Width = 64' + NL + '      end' + NL;
  TV_BLOCKS =
    '      object tvOrdersID: TcxGridDBColumn' + NL +
    '        Caption = ''Id''' + NL +
    '        DataBinding.FieldName = ''ID''' + NL +
    '        Width = 40' + NL +
    '      end' + NL +
    '      object tvOrdersSTATUS_ICON: TcxGridDBColumn' + NL +
    '        Caption = ''State''' + NL +
    '        OnCustomDrawCell = tvOrdersSTATUS_ICONCustomDrawCell' + NL +
    '        Width = 24' + NL +
    '      end' + NL +
    '      object tvOrdersPRICE: TcxGridDBColumn' + NL +
    '        Caption = ''Price''' + NL +
    '        DataBinding.FieldName = ''PRICE''' + NL +
    '        PropertiesClassName = ''TcxSpinEditProperties''' + NL +
    '        Properties.ValueType = vtFloat' + NL +
    '        Width = 72' + NL +
    '      end' + NL +
    '      object tvOrdersTOTAL: TcxGridDBColumn' + NL +
    '        Caption = ''Total''' + NL +
    '        DataBinding.FieldName = ''TOTAL''' + NL +
    '      end' + NL +
    '      object tvOrdersSTATUS_NAME: TcxGridDBColumn' + NL +
    '        Caption = ''Status''' + NL +
    '        DataBinding.FieldName = ''STATUS_NAME''' + NL +
    '      end' + NL +
    '      object tvOrdersNOTE: TcxGridDBColumn' + NL +
    '        Caption = ''Note''' + NL +
    '        DataBinding.FieldName = ''NOTE''' + NL +
    '      end' + NL +
    '      object tvOrdersLABEL_TEXT: TcxGridDBColumn' + NL +
    '        Caption = ''Label''' + NL +
    '        OnGetDisplayText = tvOrdersLABEL_TEXTGetDisplayText' + NL +
    '        Width = 80' + NL +
    '      end' + NL;
  TV_DECLS =
    '    tvOrdersQTY: TcxGridDBColumn;' + NL +
    '    tvOrdersID: TcxGridDBColumn;' + NL +
    '    tvOrdersSTATUS_ICON: TcxGridDBColumn;' + NL +
    '    tvOrdersPRICE: TcxGridDBColumn;' + NL +
    '    tvOrdersTOTAL: TcxGridDBColumn;' + NL +
    '    tvOrdersSTATUS_NAME: TcxGridDBColumn;' + NL +
    '    tvOrdersNOTE: TcxGridDBColumn;' + NL +
    '    tvOrdersLABEL_TEXT: TcxGridDBColumn;' + NL +
    '    cxGrid1Level1: TcxGridLevel;' + NL;
  GRID_ITEMS_TAIL =
    '      item' + NL +
    '        FieldName = ''QTY''' + NL +
    '        Title.Caption = ''Qty''' + NL +
    '      end' + NL +
    '      item' + NL +
    '        FieldName = ''PRICE''' + NL +
    '        Title.Caption = ''Price''' + NL +
    '        Width = 72' + NL +
    '      end' + NL +
    '      item' + NL +
    '        FieldName = ''TOTAL''' + NL +
    '        Title.Caption = ''Total''' + NL +
    '      end' + NL +
    '      item' + NL +
    '        FieldName = ''STATUS_NAME''' + NL +
    '        Title.Caption = ''Status''' + NL +
    '      end' + NL +
    '      item' + NL +
    '        FieldName = ''NOTE''' + NL +
    '        Title.Caption = ''Note''' + NL +
    '      end>';
  GRID1_ANCHOR = '        Visible = True' + NL + '      end>';
  GRID2_ANCHOR = '    TabOrder = 2' + NL +
    '    TitleFont.Charset = DEFAULT_CHARSET' + NL +
    '    TitleFont.Color = clWindowText' + NL +
    '    TitleFont.Height = -12' + NL +
    '    TitleFont.Name = ''Segoe UI''' + NL +
    '    TitleFont.Style = []' + NL;
  GRID2_ID_ITEM =
    '      item' + NL +
    '        FieldName = ''ID''' + NL +
    '        Title.Caption = ''Id''' + NL +
    '        Width = 40' + NL +
    '      end' + NL;

var
  GPass, GFail: Integer;
  GFixtures: string;

procedure Check(const pName: string; pOk: Boolean; const pDetail: string = '');
begin
  if pOk then
    Inc(GPass)
  else
    Inc(GFail);
  Writeln(if pOk then 'PASS ' else 'FAIL ', pName, if pOk or (pDetail = '') then '' else ' -- ' + pDetail);
end;

function Shown(const pText: string): string;
begin
  Result := pText.Replace(#13, '\r').Replace(#10, '\n');
end;

procedure CheckText(const pName, pGot, pWant: string);
begin
  Check(pName, pGot = pWant, 'got <' + Shown(pGot) + '> want <' + Shown(pWant) + '>');
end;

procedure CheckRaises(const pName: string; const pProc: TProc; pClass: ExceptClass; const pPart: string);
var
  VGot: string;
begin
  VGot := 'no exception';
  try
    pProc;
  except
    on E: Exception do
      if (E is pClass) and E.Message.Contains(pPart) then
        VGot := ''
      else
        VGot := E.ClassName + ': ' + E.Message;
  end;
  Check(pName, VGot = '', VGot);
end;

function Text(const pBytes: TBytes): string;
begin
  Result := TEncoding.ANSI.GetString(pBytes);
end;

function Fixture: TGridCopyForm;
begin
  Result := Default(TGridCopyForm);
  Result.DfmFile := TPath.Combine(GFixtures, 'uGridWrite.dfm');
  Result.DfmBytes := TFile.ReadAllBytes(Result.DfmFile);
  Result.UnitFile := TPath.Combine(GFixtures, 'uGridWrite.pas');
  Result.UnitBytes := TFile.ReadAllBytes(Result.UnitFile);
end;

function Row(const pField: string; pKind: TFrFieldKind; const pCaption: string; pWidth: Integer): TGridWriteRow;
begin
  Result := Default(TGridWriteRow);
  Result.FieldName := pField;
  Result.Kind := pKind;
  Result.Caption := pCaption;
  Result.Width := pWidth;
end;

{ The rows of table ORDERS in repository order, as --make-repo stores them. }
function FixtureRows: TArray<TGridWriteRow>;
var
  VIcon, VPrice, VTotal, VLabel: TGridWriteRow;
begin
  VIcon := Row('STATUS_ICON', frkGraphical, 'State', 24);
  VIcon.UnboundKind := fukGraphic;
  VIcon.DrawCellBody := DRAW_BODY;
  VPrice := Row('PRICE', frkData, 'Price', 72);
  VPrice.EditorClass := 'TcxSpinEditProperties';
  VPrice.Editor := 'Properties.ValueType = vtFloat';
  VTotal := Row('TOTAL', frkCalc, 'Total', 0);
  VTotal.EditorClass := 'TcxCalcEditProperties';
  VTotal.Editor := 'Properties.Precision = 2';
  VLabel := Row('LABEL_TEXT', frkGraphical, 'Label', 80);
  VLabel.UnboundKind := fukText;
  VLabel.DisplayTextBody := TEXT_BODY;
  Result := [Row('ID', frkData, 'Id', 40), Row('QTY', frkData, 'Qty', 0), VIcon, VPrice, VTotal,
    Row('STATUS_NAME', frkLookup, 'Status', 0), Row('NOTE', frkData, 'Note', 0), VLabel];
end;

function Request(const pView: string; const pRows: TArray<TGridWriteRow>): TGridWriteRequest;
begin
  Result := Default(TGridWriteRequest);
  Result.View := pView;
  Result.TableName := 'ORDERS';
  Result.Rows := pRows;
end;

function PlanOf(const pView: string): TGridWritePlan;
begin
  Result := PlanGridWrite(Fixture, Request(pView, FixtureRows));
end;

function OutputOf(const pOutputs: TArray<TDfmwOutput>; const pExt: string): string;
var
  VOutput: TDfmwOutput;
begin
  Result := '';
  for VOutput in pOutputs do
    if SameText(ExtractFileExt(VOutput.FileName), pExt) then
      Exit(Text(VOutput.NewBytes));
end;

{ ---- plan, text, JSON ---- }

procedure TestPlanTableView;
var
  VPlan: TGridWritePlan;
  VLines: TArray<string>;
  VJson: TJSONObject;
  VColumns: TJSONArray;
  VFormName: string;
begin
  CheckText('W1 the table of the view''s dataset (UpdateOptions.UpdateTableName)',
    GridWriteTableOf(Fixture, 'tvOrders', VFormName) + '|' + VFormName, 'ORDERS|frmWrite');
  VPlan := PlanOf('tvOrders');
  Check('W2 a column for every row but QTY (it has one): 7 inserts, none blocked',
    (Length(VPlan.Changes) = TV_NEW) and (Length(GridWriteDefaultIds(VPlan)) = TV_NEW), IntToStr(Length(VPlan.Changes)));
  Check('W3 the plan id is 16 hex digits and the same for the same input',
    (Length(VPlan.PlanId) = PLAN_ID_LENGTH) and (VPlan.PlanId = PlanOf('tvOrders').PlanId), VPlan.PlanId);
  VLines := RenderGridWriteText(VPlan);
  CheckText('W4 text', string.Join('|', VLines), '# plan ' + VPlan.PlanId
    + '|write-grid ORDERS -> tvOrders (TcxGridDBTableView) in uGridWrite.dfm: 7 changes, 0 blocked'
    + '|direction repo-to-dfm, 7 changes, 0 blocked, 0 unchecked'
    + '|[1] insert uGridWrite.dfm tvOrdersID:  -> TcxGridDBColumn ID'
    + '|[2] insert uGridWrite.dfm tvOrdersSTATUS_ICON:  -> TcxGridDBColumn (graphic STATUS_ICON) OnCustomDrawCell = tvOrdersSTATUS_ICONCustomDrawCell'
    + '|[3] insert uGridWrite.dfm tvOrdersPRICE:  -> TcxGridDBColumn PRICE'
    + '|[4] insert uGridWrite.dfm tvOrdersTOTAL:  -> TcxGridDBColumn TOTAL (calculated)'
    + '|  NOTE: editor TcxCalcEditProperties left out: no item of the form uses it, so the form may not load it'
    + '|[5] insert uGridWrite.dfm tvOrdersSTATUS_NAME:  -> TcxGridDBColumn STATUS_NAME (lookup)'
    + '|[6] insert uGridWrite.dfm tvOrdersNOTE:  -> TcxGridDBColumn NOTE'
    + '|  NOTE: memOrders has no persistent field NOTE: the column shows nothing until it has (Write Field Info into Dataset)'
    + '|[7] insert uGridWrite.dfm tvOrdersLABEL_TEXT:  -> TcxGridDBColumn (text LABEL_TEXT) OnGetDisplayText = tvOrdersLABEL_TEXTGetDisplayText');
  VJson := TJSONObject.ParseJSONValue(RenderGridWriteJson(VPlan)) as TJSONObject;
  try
    Check('W5 JSON head: verb, plan, form, view, class, table',
      (VJson <> nil) and (VJson.GetValue<string>('verb') = 'write-grid') and (VJson.GetValue<string>('plan') = VPlan.PlanId)
      and (VJson.GetValue<string>('form') = 'frmWrite') and (VJson.GetValue<string>('view') = 'tvOrders')
      and (VJson.GetValue<string>('class') = 'TcxGridDBTableView') and (VJson.GetValue<string>('table') = 'ORDERS')
      and (VJson.GetValue<string>('dfm') = Fixture.DfmFile));
    VColumns := VJson.GetValue<TJSONArray>('columns');
    Check('W6 JSON columns: the existing one first (new false, its editor, width, caption), then the 7 new in order',
      (VColumns.Count = TV_NEW + 1)
      and (VColumns.Items[0].GetValue<string>('column') = 'tvOrdersQTY') and not VColumns.Items[0].GetValue<Boolean>('new')
      and (VColumns.Items[0].GetValue<string>('propertiesClass') = 'TcxSpinEditProperties')
      and (VColumns.Items[0].GetValue<Integer>('width') = 64) and (VColumns.Items[0].GetValue<string>('caption') = 'Quantity')
      and (VColumns.Items[1].GetValue<string>('column') = 'tvOrdersID') and VColumns.Items[1].GetValue<Boolean>('new')
      and (VColumns.Items[1].GetValue<Integer>('index') = 1)
      and (VColumns.Items[2].GetValue<string>('unbound') = 'graphic') and (VColumns.Items[2].GetValue<string>('field') = 'STATUS_ICON')
      and (VColumns.Items[2].GetValue<TJSONArray>('events').Items[0].GetValue<string>('handler') = 'tvOrdersSTATUS_ICONCustomDrawCell')
      and (VColumns.Items[TV_NEW].GetValue<string>('unbound') = 'text'),
      if VJson = nil then 'no JSON' else VJson.ToJSON);
    Check('W7 JSON changeSet is the change set (direction repo-to-dfm, 7 changes)',
      (VJson.GetValue<TJSONObject>('changeSet').GetValue<string>('direction') = 'repo-to-dfm')
      and (VJson.GetValue<TJSONObject>('changeSet').GetValue<Integer>('count') = TV_NEW));
  finally
    VJson.Free;
  end;
end;

{ ---- the applied bytes ---- }

procedure TestApplyTableView;
var
  VForm: TGridCopyForm;
  VPlan: TGridWritePlan;
  VOutputs: TArray<TDfmwOutput>;
  VDfm, VPas: string;
  VAgain: TGridCopyForm;
  VSecond: TGridWritePlan;
begin
  VForm := Fixture;
  VPlan := PlanGridWrite(VForm, Request('tvOrders', FixtureRows));
  VOutputs := ApplyGridWrite(VPlan, GridWriteDefaultIds(VPlan));
  Check('A1 two outputs: the DFM and the unit', Length(VOutputs) = 2, IntToStr(Length(VOutputs)));
  VDfm := OutputOf(VOutputs, '.dfm');
  CheckText('A2 the DFM is the fixture plus the 7 column blocks after tvOrdersQTY, nothing else changed', VDfm,
    Text(VForm.DfmBytes).Replace(QTY_ANCHOR, QTY_ANCHOR + TV_BLOCKS));
  VPas := OutputOf(VOutputs, '.pas');
  Check('A3 the unit declares the 7 columns after tvOrdersQTY', VPas.Contains(TV_DECLS), Shown(VPas));
  Check('A4 the unit declares and implements the two handlers',
    VPas.Contains('    procedure tvOrdersSTATUS_ICONCustomDrawCell(Sender: TcxCustomGridTableView; ACanvas: TcxCanvas; AViewInfo: TcxGridTableDataCellViewInfo; var ADone: Boolean);')
    and VPas.Contains('    procedure tvOrdersLABEL_TEXTGetDisplayText(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord; var AText: string);')
    and VPas.Contains('procedure TfrmWrite.tvOrdersSTATUS_ICONCustomDrawCell(')
    and VPas.Contains('procedure TfrmWrite.tvOrdersLABEL_TEXTGetDisplayText('), Shown(VPas));
  Check('A5 the handler bodies: the field macro became the field component, the text body is as stored',
    VPas.Contains('if memOrdersQTY.AsInteger > 10 then') and VPas.Contains(TEXT_BODY), Shown(VPas));
  Check('A6 the unit is the fixture plus inserted lines only (every fixture line is still there, in order)',
    VPas.StartsWith(Copy(Text(VForm.UnitBytes), 1, Text(VForm.UnitBytes).IndexOf('    tvOrdersQTY')))
    and VPas.EndsWith('end.' + NL));
  VAgain := VForm;
  VAgain.DfmBytes := VOutputs[0].NewBytes;
  VAgain.UnitBytes := VOutputs[1].NewBytes;
  VSecond := PlanGridWrite(VAgain, Request('tvOrders', FixtureRows));
  Check('A7 a second write has nothing to do: 0 changes and a remark',
    (Length(VSecond.Changes) = 0) and (Length(VSecond.Remarks) = 1)
    and VSecond.Remarks[0].Contains('tvOrders has a column for every field and entry of ORDERS'),
    string.Join('|', RenderGridWriteText(VSecond)));
  Check('A8 nothing chosen = no output', Length(ApplyGridWrite(VPlan, nil)) = 0);
end;

procedure TestDbGrid;
var
  VForm: TGridCopyForm;
  VPlan: TGridWritePlan;
  VOutputs: TArray<TDfmwOutput>;
  VText: string;
  VI, VBlocked: Integer;
begin
  VForm := Fixture;
  VPlan := PlanGridWrite(VForm, Request('DBGrid1', FixtureRows));
  VBlocked := 0;
  for VI := 0 to High(VPlan.Changes) do
    if VPlan.Changes[VI].Blocked <> '' then
      Inc(VBlocked);
  Check('G1 TDBGrid1: ID is there; 5 columns, the 2 unbound entries blocked',
    (Length(VPlan.Changes) = GRID_NEW + GRID_BLOCKED) and (VBlocked = GRID_BLOCKED), string.Join('|', RenderGridWriteText(VPlan)));
  Check('G2 the blocked reason and the TDBGrid target',
    (VPlan.Changes[1].Blocked = 'TDBGrid has no unbound column') and (VPlan.Changes[0].Target = 'uGridWrite.dfm DBGrid1')
    and (VPlan.Changes[0].Prop = 'Columns[1]') and (VPlan.Changes[0].NewValue = 'QTY'), string.Join('|', RenderGridWriteText(VPlan)));
  VOutputs := ApplyGridWrite(VPlan, GridWriteDefaultIds(VPlan));
  Check('G3 one output: the DFM only (a TColumn has no declaration)', Length(VOutputs) = 1);
  CheckText('G4 the DFM: the 5 items appended after the ID item, which keeps every byte', OutputOf(VOutputs, '.dfm'),
    Text(VForm.DfmBytes).Replace(GRID1_ANCHOR, '        Visible = True' + NL + '      end' + NL + GRID_ITEMS_TAIL));
  VPlan := PlanGridWrite(VForm, Request('DBGrid2', FixtureRows));
  VOutputs := ApplyGridWrite(VPlan, GridWriteDefaultIds(VPlan));
  VText := OutputOf(VOutputs, '.dfm');
  CheckText('G5 a TDBGrid without Columns gets Columns with every field, in order', VText,
    Text(VForm.DfmBytes).Replace(GRID2_ANCHOR, GRID2_ANCHOR + '    Columns = <' + NL + GRID2_ID_ITEM + GRID_ITEMS_TAIL + NL));
  Check('G6 ...and a remark that the grid showed every field before',
    (Length(VPlan.Remarks) = 1) and VPlan.Remarks[0].Contains('DBGrid2 had no persistent columns'), string.Join('|', VPlan.Remarks));
end;

{ ---- selection and refusals ---- }

procedure TestSelectAndRefusals;
var
  VPlan, VOther: TGridWritePlan;
  VIds: TArray<Integer>;
  VForm: TGridCopyForm;
  VRows: TArray<TGridWriteRow>;
  VOutputs: TArray<TDfmwOutput>;
begin
  VPlan := PlanOf('tvOrders');
  VIds := SelectGridWrite(VPlan, ['# plan ' + VPlan.PlanId, '', '# a comment', '3']);
  Check('S1 a selection file of this plan', (Length(VIds) = 1) and (VIds[0] = 3));
  VOutputs := ApplyGridWrite(VPlan, VIds);
  Check('S2 only the chosen column is written',
    OutputOf(VOutputs, '.dfm').Contains('object tvOrdersPRICE') and not OutputOf(VOutputs, '.dfm').Contains('object tvOrdersID'));
  CheckRaises('S3 a selection of another plan', procedure begin SelectGridWrite(VPlan, ['# plan 0123456789abcdef', '1']); end,
    EGridWriteError, 'the selection is of plan 0123456789abcdef');
  VOther := PlanOf('DBGrid1');
  CheckRaises('S4 a blocked change named by id', procedure begin SelectGridWrite(VOther, ['2']); end, EFrChangeSetError, 'change 2 is blocked');
  CheckRaises('S5 applying a blocked change', procedure begin ApplyGridWrite(VOther, [2]); end, EGridWriteError, 'change 2 is blocked');
  CheckRaises('S6 an id the plan does not have', procedure begin ApplyGridWrite(VOther, [99]); end, EGridWriteError, 'no change 99');
  CheckRaises('R1 a view the form does not have', procedure begin PlanOf('tvNone'); end, EGridWriteError, 'no grid view tvNone');
  CheckRaises('R2 a component that is no grid of the slice', procedure begin PlanOf('memOrders'); end, EGridWriteError,
    'memOrders is a TFDMemTable');
  VForm := Fixture;
  VForm.UnitBytes := nil;
  VForm.UnitFile := '';
  VOther := PlanGridWrite(VForm, Request('tvOrders', FixtureRows));
  Check('R3 no unit: every cxGrid column is blocked (it needs its declaration)',
    (Length(VOther.Changes) = TV_NEW) and (VOther.Changes[0].Blocked = 'no unit: a new column needs its declaration in the form class')
    and (Length(GridWriteDefaultIds(VOther)) = 0));
  VForm := Fixture;
  VForm.UnitBytes := TEncoding.ANSI.GetBytes(Text(VForm.UnitBytes).Replace('cxGraphics, ', ''));
  VOther := PlanGridWrite(VForm, Request('tvOrders', FixtureRows));
  Check('R4 a unit that does not use cxGraphics: the graphic entry is blocked, the text entry is not',
    (VOther.Changes[1].Blocked = 'the interface section of the unit does not use cxGraphics (OnCustomDrawCell)')
    and (VOther.Changes[TV_NEW - 1].Blocked = ''), string.Join('|', RenderGridWriteText(VOther)));
  VRows := FixtureRows;
  VRows[2].DrawCellBody := 'if {{NOSUCH}}.IsNull then Exit;';
  VOther := PlanGridWrite(Fixture, Request('tvOrders', VRows));
  Check('R5 a handler macro the dataset cannot resolve blocks the column', VOther.Changes[1].Blocked.Contains('NOSUCH'),
    VOther.Changes[1].Blocked);
  VRows := [Row('PRICE', frkData, 'Price', 0)];
  VRows[0].ColumnName := 'colPrice';
  VOther := PlanGridWrite(Fixture, Request('tvOrders', VRows));
  Check('R6 the COLUMN_NAME the repository holds names the new column',
    (Length(VOther.Changes) = 1) and (VOther.Changes[0].Target = 'uGridWrite.dfm colPrice'));
  VRows := [Row('STATUS_ICON', frkGraphical, '', 0)];
  VRows[0].UnboundKind := fukGraphic;
  VRows[0].ColumnName := 'tvOrdersQTY';
  VOther := PlanGridWrite(Fixture, Request('tvOrders', VRows));
  Check('R7 a column whose name the repository holds for the row stands for it (no field needed)', Length(VOther.Changes) = 0);
  VRows := [Row('tvOrdersID', frkData, '', 0)];
  VRows[0].FieldName := 'X';
  VRows[0].ColumnName := 'cxGrid1';
  VOther := PlanGridWrite(Fixture, Request('tvOrders', VRows));
  Check('R8 a stored name another component has: a number is added',
    (Length(VOther.Changes) = 1) and (VOther.Changes[0].Target = 'uGridWrite.dfm cxGrid11'), VOther.Changes[0].Target);
end;

{ ---- the repository side ---- }

procedure Exec(pConn: TFDConnection; const pSql: string);
begin
  pConn.ExecSQL(pSql);
end;

function NullIfEmpty(const pText: string): Variant;
begin
  if pText = '' then
    Result := Null
  else
    Result := pText;
end;

procedure InsertField(pConn: TFDConnection; const pTable, pField: string; const pKind: Variant; const pLabel: string;
  pWidth: Integer; const pUnbound, pText, pDraw: string);
begin
  pConn.ExecSQL('INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND", "DISPLAY_LABEL", "DISPLAY_WIDTH", ' +
    '"UNBOUND_KIND", "GRID_DISPLAYTEXT_BODY", "GRID_DRAWCELL_BODY") VALUES (:T, :F, :K, :L, :W, :U, :X, :D)',
    [pTable, pField, pKind, pLabel, pWidth, NullIfEmpty(pUnbound), NullIfEmpty(pText), NullIfEmpty(pDraw)],
    [ftString, ftString, ftInteger, ftString, ftInteger, ftString, ftString, ftString]);
end;

{ The schema-6 repository of the fixture rows (table ORDERS) plus rows the loader must leave out. }
procedure MakeRepo(const pPath: string);
var
  VConn: TFDConnection;
begin
  if TFile.Exists(pPath) then
    TFile.Delete(pPath);
  CreateRepository(pPath, REPO_SCHEMA_VERSION);
  VConn := OpenRepository(pPath, False);
  try
    InsertField(VConn, 'ORDERS', 'ID', Null, 'Id', 40, '', '', '');
    InsertField(VConn, 'OTHER', 'X', 1, 'X', 0, '', '', '');
    InsertField(VConn, 'ORDERS', 'QTY', 1, 'Qty', 0, '', '', '');
    InsertField(VConn, 'ORDERS', 'STATUS_ICON', 10, 'State', 24, 'graphic', '', DRAW_BODY);
    InsertField(VConn, 'ORDERS', 'PRICE', 1, 'Price', 72, '', '', '');
    InsertField(VConn, 'ORDERS', 'TOTAL', 2, 'Total', 0, '', '', '');
    InsertField(VConn, 'ORDERS', 'INTERNAL', 4, 'Internal', 0, '', '', '');
    InsertField(VConn, 'ORDERS', 'SUMQTY', 5, 'Sum', 0, '', '', '');
    InsertField(VConn, 'ORDERS', 'STATUS_NAME', 3, 'Status', 0, '', '', '');
    InsertField(VConn, 'ORDERS', 'NOTE', 1, 'Note', 0, '', '', '');
    InsertField(VConn, 'ORDERS', 'LABEL_TEXT', 10, 'Label', 80, 'text', TEXT_BODY, '');
    Exec(VConn, 'INSERT INTO "DL_GRID_COLUMNS" ("FORM_NAME", "VIEW_NAME", "COLUMN_NAME", "TABLE_NAME", "FIELD_NAME", ' +
      '"COLUMN_INDEX", "VIEW_CLASS", "PROPERTIES_CLASS_NAME", "PROPERTIES") VALUES (''frmWrite'', ''tvOrders'', ''tvOrdersPRICE'', ' +
      '''ORDERS'', ''PRICE'', 0, ''TcxGridDBTableView'', ''TcxSpinEditProperties'', ''Properties.ValueType = vtFloat'')');
    Exec(VConn, 'INSERT INTO "DL_GRID_COLUMNS" ("FORM_NAME", "VIEW_NAME", "COLUMN_NAME", "TABLE_NAME", "FIELD_NAME", ' +
      '"COLUMN_INDEX", "VIEW_CLASS", "CAPTION", "WIDTH") VALUES (''frmWrite'', ''tvOther'', ''tvOtherTOTAL'', ' +
      '''ORDERS'', ''TOTAL'', 0, ''TcxGridDBTableView'', ''Sum total'', 99)');
  finally
    VConn.Free;
  end;
end;

function RowNames(const pRows: TArray<TGridWriteRow>): string;
var
  VRow: TGridWriteRow;
begin
  Result := '';
  for VRow in pRows do
    Result := Result + VRow.FieldName + ',';
end;

procedure TestLoader;
var
  VPath: string;
  VConn: TFDConnection;
  VRows: TArray<TGridWriteRow>;
begin
  VPath := TPath.Combine(TPath.GetTempPath, Format('drag-lint-gridwrite-%d.dlrepo', [GetCurrentProcessId]));
  MakeRepo(VPath);
  try
    VConn := OpenRepository(VPath, True);
    try
      VRows := LoadGridWriteRows(VConn, 'frmWrite', 'tvOrders', 'orders');
      CheckText('L1 rows of the table with kinds data / calc / lookup / unbound; the stored column first, then rowid order',
        RowNames(VRows), 'PRICE,ID,QTY,STATUS_ICON,TOTAL,STATUS_NAME,NOTE,LABEL_TEXT,');
      Check('L2 the stored row: its COLUMN_NAME and editor; the others: label and width, no column name',
        (VRows[0].ColumnName = 'tvOrdersPRICE') and (VRows[0].EditorClass = 'TcxSpinEditProperties')
        and (VRows[0].Editor = 'Properties.ValueType = vtFloat') and (VRows[0].Caption = 'Price') and (VRows[0].Width = 72)
        and (VRows[1].ColumnName = '') and (VRows[1].Caption = 'Id') and (VRows[1].Width = 40) and (VRows[1].Kind = frkData));
      Check('L3 kinds and unbound entries: kind, UNBOUND_KIND, bodies',
        (VRows[3].Kind = frkGraphical) and (VRows[3].UnboundKind = fukGraphic) and (VRows[3].DrawCellBody = DRAW_BODY)
        and (VRows[4].Kind = frkCalc) and (VRows[5].Kind = frkLookup) and (VRows[7].UnboundKind = fukText)
        and (VRows[7].DisplayTextBody = TEXT_BODY) and (VRows[2].UnboundKind = fukNone));
      VRows := LoadGridWriteRows(VConn, 'frmWrite', 'tvOther', 'ORDERS');
      Check('L4 a stored CAPTION / WIDTH win over DISPLAY_LABEL / DISPLAY_WIDTH',
        (VRows[0].FieldName = 'TOTAL') and (VRows[0].Caption = 'Sum total') and (VRows[0].Width = 99)
        and (VRows[0].ColumnName = 'tvOtherTOTAL'));
      Check('L5 a table without rows gives none', Length(LoadGridWriteRows(VConn, 'frmWrite', 'tvOrders', 'NOSUCH')) = 0);
    finally
      VConn.Free;
    end;
  finally
    TFile.Delete(VPath);
  end;
  VPath := TPath.Combine(TPath.GetTempPath, Format('drag-lint-gridwrite5-%d.dlrepo', [GetCurrentProcessId]));
  CreateRepository(VPath, REPO_SCHEMA_VERSION_DERIVED);
  try
    VConn := OpenRepository(VPath, True);
    try
      CheckRaises('L6 a schema-5 repository is refused', procedure begin LoadGridWriteRows(VConn, 'f', 'v', 'T'); end,
        EFrGridModelError, 'repo migrate --apply');
    finally
      VConn.Free;
    end;
  finally
    TFile.Delete(VPath);
  end;
end;

{ `--apply DIR VIEW`: writes every change that is not blocked into DIR\uGridWrite.dfm / .pas (with backups). }
procedure ApplyTo(const pDir, pView: string);
var
  VPlan: TGridWritePlan;
  VLine: string;
begin
  GFixtures := pDir;
  try
    VPlan := PlanOf(pView);
    for VLine in RenderGridWriteText(VPlan) do
      Writeln(VLine);
    Writeln('WRITTEN ', Length(WriteOutputs(ApplyGridWrite(VPlan, GridWriteDefaultIds(VPlan)))));
  except
    on E: Exception do
    begin
      Writeln('FAILED ', E.ClassName, ': ', E.Message);
      ExitCode := 1;
    end;
  end;
end;

begin
  if (ParamCount = ARG_SECOND) and (ParamStr(ARG_SWITCH) = '--apply') then
  begin
    ApplyTo(ParamStr(ARG_FIRST), ParamStr(ARG_SECOND));
    Exit;
  end;
  if (ParamCount = ARG_FIRST) and (ParamStr(ARG_SWITCH) = '--make-repo') then
  begin
    MakeRepo(ParamStr(ARG_FIRST));
    Writeln('REPO ', ParamStr(ARG_FIRST));
    Exit;
  end;
  GFixtures := if ParamCount >= 1 then ParamStr(1)
    else TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), '..\fixtures\fieldrepo\gridwrite'));
  try
    TestPlanTableView;
    TestApplyTableView;
    TestDbGrid;
    TestSelectAndRefusals;
    TestLoader;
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
