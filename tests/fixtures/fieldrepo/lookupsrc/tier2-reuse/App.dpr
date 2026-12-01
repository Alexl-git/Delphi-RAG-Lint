program App;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client, FireDAC.Stan.Intf, FireDAC.Stan.Def,
  FireDAC.Stan.Async, FireDAC.DApt, FireDAC.Phys.SQLite, FireDAC.VCLUI.Wait,
  uOrders in 'uOrders.pas' {frmOrders};

procedure Show(pForm: TfrmOrders; const pName: string);
var
  VC: TComponent;
begin
  VC := pForm.FindComponent(pName);
  if VC = nil then
    Writeln(pName, '=none')
  else if VC is TFDTable then
    Writeln(pName, '=', VC.ClassName, ' table=', TFDTable(VC).TableName, ' readonly=', TFDTable(VC).UpdateOptions.ReadOnly,
      ' connection=', TFDTable(VC).Connection.Name, ' published=', pForm.FieldAddress(pName) <> nil)
  else
    Writeln(pName, '=', VC.ClassName, ' sql=', TFDQuery(VC).SQL.Text.Trim, ' readonly=', TFDQuery(VC).UpdateOptions.ReadOnly,
      ' connection=', TFDQuery(VC).Connection.Name, ' published=', pForm.FieldAddress(pName) <> nil);
end;

var
  VForm: TfrmOrders;
begin
  VForm := TfrmOrders.Create(nil);
  try
    Show(VForm, 'tblLookupORDERLINE');
  finally
    VForm.Free;
  end;
end.
