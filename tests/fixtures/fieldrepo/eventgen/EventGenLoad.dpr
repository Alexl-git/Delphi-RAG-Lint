program EventGenLoad;

{ Loads the fixture form the way an application does (compiled unit, linked DFM) and prints, per column / item of the three views,
  which handler each column event points at and what the text handlers answer (they RUN). run_v161_FR2EVENTS.ps1
  builds it before and after `repo gen-events` wrote the form. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, System.SysUtils, System.Classes, Vcl.Controls, Vcl.Forms, FireDAC.Stan.Def, FireDAC.Stan.Async,
  FireDAC.DApt, FireDAC.VCLUI.Wait, cxGridCustomView, cxGridCustomTableView, cxGridTableView,
  uEventGen in 'uEventGen.pas';

procedure PrintItem(pForm: TfrmEvents; pItem: TcxCustomGridTableItem);
var
  VText, VData: string;
  VHint: TCaption;
  VMulti: Boolean;
  VRect: TRect;
begin
  VText := 'x';
  if Assigned(pItem.OnGetDisplayText) then
    pItem.OnGetDisplayText(pItem, nil, VText);
  VData := 'abc';
  if Assigned(pItem.OnGetDataText) then
    pItem.OnGetDataText(pItem, 0, VData);
  VHint := '';
  VMulti := False;
  VRect := Rect(0, 0, 0, 0);
  if Assigned(pItem.OnGetCellHint) then
    pItem.OnGetCellHint(pItem, nil, nil, Point(0, 0), VHint, VMulti, VRect);
  Writeln('  ', pItem.Name, '|text=', pForm.MethodName(TMethod(pItem.OnGetDisplayText).Code), '>', VText,
    '|data=', pForm.MethodName(TMethod(pItem.OnGetDataText).Code), '>', VData,
    '|draw=', pForm.MethodName(TMethod(pItem.OnCustomDrawCell).Code),
    '|hint=', pForm.MethodName(TMethod(pItem.OnGetCellHint).Code), '>', VHint);
end;

procedure PrintView(pForm: TfrmEvents; const pName: string);
var
  VView: TcxCustomGridTableView;
  VI: Integer;
begin
  VView := pForm.FindComponent(pName) as TcxCustomGridTableView;
  Writeln(pName, '|', VView.ClassName, '|items=', VView.ItemCount);
  for VI := 0 to VView.ItemCount - 1 do
    PrintItem(pForm, VView.Items[VI]);
end;

var
  GForm: TfrmEvents;
begin
  try
    GForm := TfrmEvents.Create(nil);
    try
      PrintView(GForm, 'tvOrders');
      PrintView(GForm, 'bvOrders');
      PrintView(GForm, 'lvOrders');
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