unit uOrders;

interface

uses
  System.Classes, Data.DB, Vcl.Forms, FireDAC.Comp.Client, dmMain;

type
  TOrders = class(TForm)
    qryOrders: TFDQuery;
    qryOrdersUNITNAME: TStringField;
    qryLocal: TFDQuery;
    procedure FormShow(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure qryLocalBeforeOpen(DataSet: TDataSet);
  private
    FMTCodes: TFDMemTable;
    procedure LoadTable(pDataset: TFDMemTable; const pTable, pWhere: string);
  end;

var
  Orders: TOrders;

implementation

{$R *.dfm}

procedure TOrders.LoadTable(pDataset: TFDMemTable; const pTable, pWhere: string);
begin
  pDataset.Close;
end;

procedure TOrders.FormCreate(Sender: TObject);
begin
  FMTCodes := TFDMemTable.Create(nil);
  LoadTable(FMTCodes, 'CODES', '');
end;

procedure TOrders.FormShow(Sender: TObject);
var
  C: TComponent;
begin
  dmMain.qryUnits.Open;
  dmMain.qryUnits.Locate('ID', 1, []);
  qryOrdersUNITNAME.LookupDataSet := dmMain.qryUnits;
  if Assigned(dmMain.qryCust) then
    dmMain.qryCust.SQL.Text := 'SELECT ID FROM CUSTOMER';
  qryLocal.Filter := 'ID = 1';
  qryLocal.Open('SELECT 1 FROM RDB$DATABASE');
  C := FindComponent('qryLocal');
  with dmMain do
    qryCodes.Close;
end;

procedure TOrders.qryLocalBeforeOpen(DataSet: TDataSet);
begin
  DataSet.Filtered := True;
end;

end.