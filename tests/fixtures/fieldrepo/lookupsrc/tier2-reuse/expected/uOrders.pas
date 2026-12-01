unit uOrders;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Data.DB, FireDAC.Comp.DataSet, FireDAC.Comp.Client,
  FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Param, FireDAC.Stan.Error, FireDAC.DatS, FireDAC.Phys.Intf,
  FireDAC.DApt.Intf;

type
  TfrmOrders = class(TForm)
    FDConnection1: TFDConnection;
    qryOrders: TFDQuery;
    tblLookupCUSTOMER: TFDTable;
    tblLookupORDERLINE: TFDTable;
  private
  public
  end;

var
  frmOrders: TfrmOrders;

implementation

{$R *.dfm}

end.
