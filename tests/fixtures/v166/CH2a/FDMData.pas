unit FDMData;

{ CH2a fixture: the data module. qryOrders (ORDERS) is the master of tblLines (ORDER_LINES); the lookup
  field qryOrdersSTATUSNAME reads tblStatuses (STATUSES); qryCycleA and qryCycleB are each other's master
  (the dfm-circular-datasource shape, drawn red). }

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TFDMData = class(TDataModule)
    qryOrders: TFDQuery;
    qryOrdersORDID: TIntegerField;
    qryOrdersSTATUSID: TIntegerField;
    qryOrdersSTATUSNAME: TStringField;
    dsOrders: TDataSource;
    tblLines: TFDTable;
    dsLines: TDataSource;
    tblStatuses: TFDTable;
    qryCycleA: TFDQuery;
    dsCycleA: TDataSource;
    qryCycleB: TFDQuery;
    dsCycleB: TDataSource;
  end;

var
  FDMDataMod: TFDMData;

implementation

{$R *.dfm}

end.