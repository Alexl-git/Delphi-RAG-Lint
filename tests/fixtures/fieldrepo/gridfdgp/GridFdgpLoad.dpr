program GridFdgpLoad;

{ Loads the FDGridProvider fixture form the way an application does (compiled unit, linked DFM) and prints what
  Delphi made of the view: per column the class, field, caption, width, editor, its handlers and whether the form
  class publishes it. Then it attaches a memtable (ID, QTY, NOTE; rows 1/12/'n' and 2/3/Null) to the view and RUNS
  every OnGetDisplayText handler on both records: the provider macro dialect reads the row's values.
  run_v163_FR3WRITE.ps1 builds it before and after `repo write-grid` wrote the form. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.Classes, System.Variants, Data.DB, Vcl.Forms, FireDAC.Stan.Intf, FireDAC.Stan.Option,
  FireDAC.Stan.Def, FireDAC.Stan.Async, FireDAC.DApt, FireDAC.DatS, FireDAC.Comp.DataSet, FireDAC.Comp.Client,
  FireDAC.VCLUI.Wait, cxGridCustomView, cxGridCustomTableView, cxGridTableView, FDGP.GridView,
  uGridFdgp in 'uGridFdgp.pas';

const
  ROW_COUNT = 2;
  QTY_FIRST = 12;
  QTY_SECOND = 3;

procedure PrintItem(pForm: TfrmFdgp; pItem: TcxCustomGridTableItem);
var
  VField: string;
begin
  VField := '';
  if pItem.DataBinding is TFDGPItemDataBinding then
    VField := TFDGPItemDataBinding(pItem.DataBinding).FieldName;
  Writeln('  ', pItem.Name, '|', pItem.ClassName, '|', VField, '|caption=', pItem.Caption, '|width=',
    (pItem as TcxGridColumn).Width, '|editor=', pItem.PropertiesClassName,
    '|text=', pForm.MethodName(TMethod(pItem.OnGetDisplayText).Code),
    '|draw=', pForm.MethodName(TMethod(pItem.OnCustomDrawCell).Code),
    '|published=', (pForm.FieldAddress(pItem.Name) <> nil) and (PPointer(pForm.FieldAddress(pItem.Name))^ = Pointer(pItem)));
end;

function NewData: TFDMemTable;
begin
  Result := TFDMemTable.Create(nil);
  Result.FieldDefs.Add('ID', ftInteger);
  Result.FieldDefs.Add('QTY', ftInteger);
  Result.FieldDefs.Add('NOTE', ftString, 20);
  Result.CreateDataSet;
  Result.AppendRecord([1, QTY_FIRST, 'n']);
  Result.AppendRecord([2, QTY_SECOND, Null]);
  Result.First;
end;

procedure RunTexts(pView: TFDGPGridTableView);
var
  VI, VR: Integer;
  VItem: TcxCustomGridTableItem;
  VText, VLine: string;
begin
  Writeln('records=', pView.ViewData.RecordCount);
  for VI := 0 to pView.ItemCount - 1 do
  begin
    VItem := pView.Items[VI];
    if not Assigned(VItem.OnGetDisplayText) then
      Continue;
    VLine := '  run|' + VItem.Name;
    for VR := 0 to pView.ViewData.RecordCount - 1 do
    begin
      VText := 'x';
      VItem.OnGetDisplayText(VItem, pView.ViewData.Records[VR], VText);
      VLine := VLine + '|' + VText;
    end;
    Writeln(VLine);
  end;
end;

var
  GForm: TfrmFdgp;
  GData: TFDMemTable;
  GI: Integer;
begin
  try
    GForm := TfrmFdgp.Create(nil);
    GData := NewData;
    try
      Writeln('fvOrders|', GForm.fvOrders.ClassName, '|items=', GForm.fvOrders.ItemCount);
      for GI := 0 to GForm.fvOrders.ItemCount - 1 do
        PrintItem(GForm, GForm.fvOrders.Items[GI]);
      GForm.fvOrders.DataSet := GData;
      if GForm.fvOrders.ViewData.RecordCount = ROW_COUNT then
        RunTexts(GForm.fvOrders)
      else
        Writeln('records=', GForm.fvOrders.ViewData.RecordCount);
      GForm.fvOrders.DataSet := nil;
      Writeln('LOADED');
    finally
      GData.Free;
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
