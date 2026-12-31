unit uShopData;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TShopData = class(TDataModule)
    qryOrders: TFDQuery;
    qryOrdersTITLE: TStringField;
    qryOrdersQTY: TIntegerField;
    updOrders: TFDUpdateSQL;
    qryCustomers: TFDQuery;
    memMystery: TFDMemTable;
    dsOrders: TDataSource;
    dsCustomers: TDataSource;
    dsMystery: TDataSource;
    procedure qryOrdersBeforePost(DataSet: TDataSet);
    procedure qryOrdersTITLEGetText(Sender: TField; var Text: string; DisplayText: Boolean);
  end;

var
  ShopData: TShopData;

implementation

{$R *.dfm}

procedure TShopData.qryOrdersBeforePost(DataSet: TDataSet);
begin
  qryOrdersTITLE.AsString := Trim(qryOrdersTITLE.AsString);
end;

procedure TShopData.qryOrdersTITLEGetText(Sender: TField; var Text: string; DisplayText: Boolean);
begin
  Text := Sender.AsString;
end;

end.
