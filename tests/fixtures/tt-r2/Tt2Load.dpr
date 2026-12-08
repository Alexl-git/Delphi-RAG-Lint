program Tt2Load;

{ Loads the TT-2 fixture form the way an application does (compiled unit, linked DFM) and prints what Delphi made of
  its grids: per cxGrid column the class, field, caption, width, editor, Options.Editing and whether the form class
  publishes it; per TDBGrid the persistent columns with ReadOnly. run_v167_TT2.ps1 builds it after `repo write-grid`
  wrote the form. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.Classes, Vcl.Forms, Vcl.DBGrids, cxGridCustomView, cxGridCustomTableView, cxGridTableView,
  cxGridDBDataDefinitions,
  uTt2 in 'uTt2.pas';

procedure PrintView(pForm: TfrmTt2; const pName: string);
var
  VView: TcxCustomGridTableView;
  VItem: TcxCustomGridTableItem;
  VI: Integer;
  VField: string;
begin
  VView := pForm.FindComponent(pName) as TcxCustomGridTableView;
  Writeln(pName, '|', VView.ClassName, '|items=', VView.ItemCount);
  for VI := 0 to VView.ItemCount - 1 do
  begin
    VItem := VView.Items[VI];
    VField := '';
    if VItem.DataBinding is TcxGridItemDBDataBinding then
      VField := TcxGridItemDBDataBinding(VItem.DataBinding).FieldName;
    Writeln('  ', VItem.Name, '|', VItem.ClassName, '|', VField, '|caption=', VItem.Caption, '|width=',
      (VItem as TcxGridColumn).Width, '|editor=', VItem.PropertiesClassName, '|editing=', VItem.Options.Editing,
      '|published=', (pForm.FieldAddress(VItem.Name) <> nil) and (PPointer(pForm.FieldAddress(VItem.Name))^ = Pointer(VItem)));
  end;
end;

procedure PrintGrid(pForm: TfrmTt2; const pName: string);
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
        '|width=', VGrid.Columns[VI].Width, '|readonly=', VGrid.Columns[VI].ReadOnly);
end;

var
  GForm: TfrmTt2;
begin
  try
    GForm := TfrmTt2.Create(nil);
    try
      PrintView(GForm, 'tvX');
      PrintView(GForm, 'tvNew');
      PrintView(GForm, 'tvQry');
      PrintView(GForm, 'tvQry2');
      PrintGrid(GForm, 'DBGrid1');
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