unit uOrders;

interface

uses
  System.Classes, Data.DB, Vcl.Forms, FireDAC.Comp.Client;

type
  TOrders = class(TForm)
    qryOrders: TFDQuery;
    qryOrdersUNITNAME: TStringField;
    qryLocal: TFDQuery;
    procedure FormShow(Sender: TObject);
  end;

var
  Orders: TOrders;

implementation

{$R *.dfm}

procedure TOrders.FormShow(Sender: TObject);
begin
  qryLocal.Filter := 'ID = 1';
  qryLocal.Filtered := True;
  qryLocal.Open;
end;

end.
