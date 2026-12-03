unit FJData;

{ CH1b fixture: the data module. qryOrders reads ORDERS (the journey's table); tblCust is
  CUSTOMERS, which also has a STATUS column (must NOT join the ORDERS.STATUS journey). }

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TFJData = class(TDataModule)
    qryOrders: TFDQuery;
    qryOrdersID: TIntegerField;
    qryOrdersSTATUS: TStringField;
    dsOrders: TDataSource;
    tblCust: TFDTable;
    tblCustSTATUS: TStringField;
    dsCust: TDataSource;
    procedure qryOrdersBeforePost(DataSet: TDataSet);
    procedure qryOrdersSTATUSValidate(Sender: TField);
  public
    procedure SaveAll;
  end;

var
  FJDataMod: TFJData;

implementation

{$R *.dfm}

procedure TFJData.qryOrdersBeforePost(DataSet: TDataSet);
begin
  if qryOrdersSTATUS.AsString = '' then
    qryOrdersSTATUS.AsString:= 'N';
end;

procedure TFJData.qryOrdersSTATUSValidate(Sender: TField);
begin
  if Length(Sender.AsString) > 1 then
    Abort;
end;

procedure TFJData.SaveAll;
begin
  qryOrders.ApplyUpdates(0);
  tblCust.Post;
end;

end.