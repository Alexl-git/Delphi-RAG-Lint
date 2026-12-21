unit uDmFat;

{ D08 fixture: the fat data module of D04 (customer atom = master / detail + lookup, order atom, shared connection,
  transaction, an update object two atoms name, a log dataset only the module's code uses). OpenCustomer moves with
  the customer part and calls LogIt, which stays: the new module reaches it as DmFat.LogIt. }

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
    /// <summary>Connects and opens the customers.</summary>
    procedure OpenCustomer;
    /// <summary>Writes one line to the log table.</summary>
    procedure LogIt(const pMsg: string);
  end;

var
  DmFat: TDmFat;

implementation

{%CLASSGROUP 'System.Classes.TPersistent'}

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
  LogIt('customers open');
end;

procedure TDmFat.LogIt(const pMsg: string);
begin
  qryLog.ParamByName('MSG').AsString:= pMsg;
  qryLog.ExecSQL;
end;

end.