unit uOrders;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Data.DB, FireDAC.Comp.DataSet, FireDAC.Comp.Client,
  FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Param, FireDAC.Stan.Error, FireDAC.DatS, FireDAC.Phys.Intf,
  FireDAC.DApt.Intf;

type
  TfrmOrders = class(TForm)
    qryOrders: TFDQuery;
  private
  public
  end;

var
  frmOrders: TfrmOrders;

implementation

uses
  uLookups;

{$R *.dfm}

end.
