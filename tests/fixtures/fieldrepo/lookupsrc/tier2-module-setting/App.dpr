program App;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client, FireDAC.Stan.Intf, FireDAC.Stan.Def,
  FireDAC.Stan.Async, FireDAC.DApt, FireDAC.Phys.SQLite, FireDAC.VCLUI.Wait,
  uLookups in 'uLookups.pas' {dmlSystemLookup: TDataModule},
  uOrders in 'uOrders.pas' {frmOrders};

var
  VModule: TdmlSystemLookup;
  VForm: TfrmOrders;
  VC: TComponent;
begin
  VModule := TdmlSystemLookup.Create(nil);
  VForm := TfrmOrders.Create(nil);
  try
    VC := VModule.FindComponent('tblLookupCUSTOMER');
    if VC is TFDTable then
      Writeln('tblLookupCUSTOMER=', VC.ClassName, ' table=', TFDTable(VC).TableName, ' readonly=',
        TFDTable(VC).UpdateOptions.ReadOnly, ' connection=', TFDTable(VC).Connection.Name, ' published=',
        VModule.FieldAddress('tblLookupCUSTOMER') <> nil)
    else
      Writeln('tblLookupCUSTOMER=none');
  finally
    VForm.Free;
    VModule.Free;
  end;
end.
