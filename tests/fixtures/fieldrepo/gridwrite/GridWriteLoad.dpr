program GridWriteLoad;

{ Loads the fixture form the way an application does (compiled unit, linked DFM) and prints what Delphi made of its
  grids: per cxGrid column the class, field, caption, width, editor, which handler each event points at and what its
  OnGetDisplayText handler answers, whether the form class publishes it; per TDBGrid the persistent columns.
  run_v160_FRWRITE.ps1 builds it before and after `repo write-grid` wrote the form. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.Classes, Vcl.Forms, Vcl.DBGrids, FireDAC.Stan.Def, FireDAC.Stan.Async, FireDAC.DApt,
  FireDAC.VCLUI.Wait, cxGridCustomView, cxGridCustomTableView, cxGridTableView, cxGridDBDataDefinitions,
  uGridWrite in 'uGridWrite.pas';

procedure PrintItem(pForm: TfrmWrite; pItem: TcxCustomGridTableItem);
var
  VText, VField: string;
begin
  VText := 'x';
  if Assigned(pItem.OnGetDisplayText) then
    pItem.OnGetDisplayText(pItem, nil, VText);
  VField := '';
  if pItem.DataBinding is TcxGridItemDBDataBinding then
    VField := TcxGridItemDBDataBinding(pItem.DataBinding).FieldName;
  Writeln('  ', pItem.Name, '|', pItem.ClassName, '|', VField, '|caption=', pItem.Caption, '|width=', (pItem as TcxGridColumn).Width,
    '|editor=', pItem.PropertiesClassName, '|text=', pForm.MethodName(TMethod(pItem.OnGetDisplayText).Code), '>', VText,
    '|draw=', pForm.MethodName(TMethod(pItem.OnCustomDrawCell).Code),
    '|published=', (pForm.FieldAddress(pItem.Name) <> nil) and (PPointer(pForm.FieldAddress(pItem.Name))^ = Pointer(pItem)));
end;

procedure PrintView(pForm: TfrmWrite; const pName: string);
var
  VView: TcxCustomGridTableView;
  VI: Integer;
begin
  VView := pForm.FindComponent(pName) as TcxCustomGridTableView;
  Writeln(pName, '|', VView.ClassName, '|items=', VView.ItemCount);
  for VI := 0 to VView.ItemCount - 1 do
    PrintItem(pForm, VView.Items[VI]);
end;

procedure PrintGrid(pForm: TfrmWrite; const pName: string);
var
  VGrid: TDBGrid;
  VI: Integer;
begin
  VGrid := pForm.FindComponent(pName) as TDBGrid;
  Writeln(pName, '|TDBGrid|columns=', VGrid.Columns.Count, '|state=',
    if VGrid.Columns.State = csCustomized then 'customized' else 'default');
  if VGrid.Columns.State = csCustomized then
    for VI := 0 to VGrid.Columns.Count - 1 do
      Writeln('  ', VI, '|', VGrid.Columns[VI].FieldName, '|caption=', VGrid.Columns[VI].Title.Caption,
        '|width=', VGrid.Columns[VI].Width);
end;

var
  GForm: TfrmWrite;
begin
  try
    GForm := TfrmWrite.Create(nil);
    try
      PrintView(GForm, 'tvOrders');
      PrintGrid(GForm, 'DBGrid1');
      PrintGrid(GForm, 'DBGrid2');
      Writeln('LOADED');
    finally
      GForm.Free;
    end;
  except
    on E: Exception do
    begin
      Writeln('FAILED ', E.ClassName, ': ', E.Message);
      ExitCode := 1;
    end;
  end;
end.
