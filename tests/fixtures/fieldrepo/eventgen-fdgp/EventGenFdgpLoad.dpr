program EventGenFdgpLoad;

{ Loads the FDGridProvider gen-events fixture form the way an application does (compiled unit, linked DFM), attaches a
  memtable (ID, QTY, PRICE, NOTE; rows 1/12/1.5/'n' and 2/3/2.5/Null) and prints per column which handler each event
  points at and what the text handlers answer on both records (they RUN: the provider macro dialect reads the row).
  run_v164_FDGPEVENTS.ps1 builds it before and after `repo gen-events` wrote the form. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.Classes, System.Variants, Data.DB, Vcl.Forms, FireDAC.Stan.Intf, FireDAC.Stan.Option,
  FireDAC.Stan.Def, FireDAC.Stan.Async, FireDAC.DApt, FireDAC.DatS, FireDAC.Comp.DataSet, FireDAC.Comp.Client,
  FireDAC.VCLUI.Wait, cxGridCustomView, cxGridCustomTableView, cxGridTableView, FDGP.GridView,
  uEventGenFdgp in 'uEventGenFdgp.pas';

const
  ROW_COUNT = 2;
  QTY_FIRST = 12;
  QTY_SECOND = 3;
  PRICE_FIRST = 1.5;
  PRICE_SECOND = 2.5;

function NewData: TFDMemTable;
begin
  Result := TFDMemTable.Create(nil);
  Result.FieldDefs.Add('ID', ftInteger);
  Result.FieldDefs.Add('QTY', ftInteger);
  Result.FieldDefs.Add('PRICE', ftFloat);
  Result.FieldDefs.Add('NOTE', ftString, 20);
  Result.CreateDataSet;
  Result.AppendRecord([1, QTY_FIRST, PRICE_FIRST, 'n']);
  Result.AppendRecord([2, QTY_SECOND, PRICE_SECOND, Null]);
  Result.First;
end;

procedure PrintItem(pForm: TfrmEventsFdgp; pView: TFDGPGridTableView; pItem: TcxCustomGridTableItem);
var
  VR: Integer;
  VText, VData, VTexts, VDatas: string;
begin
  VTexts := '';
  VDatas := '';
  for VR := 0 to pView.ViewData.RecordCount - 1 do
  begin
    VText := 'x';
    if Assigned(pItem.OnGetDisplayText) then
      pItem.OnGetDisplayText(pItem, pView.ViewData.Records[VR], VText);
    VData := 'abc';
    if Assigned(pItem.OnGetDataText) then
      pItem.OnGetDataText(pItem, pView.ViewData.Records[VR].RecordIndex, VData);
    VTexts := VTexts + '>' + VText;
    VDatas := VDatas + '>' + VData;
  end;
  Writeln('  ', pItem.Name, '|text=', pForm.MethodName(TMethod(pItem.OnGetDisplayText).Code), VTexts,
    '|data=', pForm.MethodName(TMethod(pItem.OnGetDataText).Code), VDatas,
    '|draw=', pForm.MethodName(TMethod(pItem.OnCustomDrawCell).Code));
end;

var
  GForm: TfrmEventsFdgp;
  GData: TFDMemTable;
  GI: Integer;
begin
  try
    GForm := TfrmEventsFdgp.Create(nil);
    GData := NewData;
    try
      GForm.fvOrders.DataSet := GData;
      Writeln('fvOrders|', GForm.fvOrders.ClassName, '|items=', GForm.fvOrders.ItemCount, '|records=',
        GForm.fvOrders.ViewData.RecordCount);
      if GForm.fvOrders.ViewData.RecordCount = ROW_COUNT then
        for GI := 0 to GForm.fvOrders.ItemCount - 1 do
          PrintItem(GForm, GForm.fvOrders, GForm.fvOrders.Items[GI]);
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
