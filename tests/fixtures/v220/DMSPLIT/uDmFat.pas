unit uDmFat;

{ D04 fixture: one fat data module. Two customer datasets in a master / detail pair with a lookup (one atom),
  two order atoms that share a consumer, a connection, a transaction, an update object two atoms name, and a log
  dataset only the module's own code uses. }

interface

uses
  System.Classes, System.SysUtils, Data.DB, FireDAC.Comp.Client, FireDAC.Comp.DataSet;

type
  TDmFat = class(TDataModule)
    conMain: TFDConnection;
    trnMain: TFDTransaction;
    updShared: TFDUpdateSQL;
    qryCust: TFDQuery;
    qryCustNAME: TStringField;
    qryCustCOUNTRY: TStringField;
    dsCust: TDataSource;
    qryCustOrders: TFDQuery;
    qryCountry: TFDQuery;
    qryOrder: TFDQuery;
    dsOrder: TDataSource;
    qryOrderItems: TFDQuery;
    qryLog: TFDQuery;
    procedure qryCustBeforePost(DataSet: TDataSet);
    procedure qryOrderAfterOpen(DataSet: TDataSet);
  public
    procedure OpenCustomer;
    procedure LogIt(const pMsg: string);
  end;

var
  DmFat: TDmFat;

implementation

{$R *.dfm}

procedure TDmFat.qryCustBeforePost(DataSet: TDataSet);
begin
  if qryCustNAME.AsString = '' then
    Abort;
end;

procedure TDmFat.qryOrderAfterOpen(DataSet: TDataSet);
begin
  qryOrderItems.Open;
end;

procedure TDmFat.OpenCustomer;
begin
  conMain.Connected:= True;
  qryCust.Open;
end;

procedure TDmFat.LogIt(const pMsg: string);
begin
  qryLog.ParamByName('MSG').AsString:= pMsg;
  qryLog.ExecSQL;
end;

end.
