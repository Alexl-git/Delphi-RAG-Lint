unit DmMain;

interface

uses
  System.SysUtils, System.Classes, Data.DB, FireDAC.Comp.Client, FireDAC.Comp.DataSet;

type
  TdmMain = class(TDataModule)
    conn: TFDConnection;
    trn: TFDTransaction;
    qryCust: TFDQuery;
    qryCustNAME: TStringField;
    updCust: TFDUpdateSQL;
    dsCust: TDataSource;
    qryOrders: TFDQuery;
    qryUnused: TFDQuery;
    procedure qryCustBeforePost(DataSet: TDataSet);
  public
    procedure Reload;
  end;

var
  dmMain: TdmMain;

implementation

{$R *.dfm}

procedure TdmMain.qryCustBeforePost(DataSet: TDataSet);
begin
  qryCustNAME.AsString := Trim(qryCustNAME.AsString);
end;

procedure TdmMain.Reload;
begin
  qryOrders.Close;
  qryOrders.Open;
end;

end.
