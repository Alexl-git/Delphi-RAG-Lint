unit uOrders;

interface

uses
  System.Classes, Data.DB, Vcl.Forms, FireDAC.Comp.Client, dmA, dmB, dmC, uLoad;

type
  TOrders = class(TForm)
    qryOrders: TFDQuery;
    qryOrdersUNITNAME: TStringField;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
  private
    FMTCodes: TFDMemTable;
    FMTCodeG: TFDMemTable;
    function GetSql: string;
  end;

var
  Orders: TOrders;

implementation

{$R *.dfm}

function TOrders.GetSql: string;
begin
  Result := 'SELECT ID, NAME FROM CUSTF';
end;

procedure TOrders.FormCreate(Sender: TObject);
begin
  FMTCodes := TFDMemTable.Create(nil);
  LoadOne(FMTCodes, 'CODES', '');
  FMTCodeG := TFDMemTable.Create(nil);
  LoadTwo(FMTCodeG, 'CODEG', '');
end;

procedure TOrders.FormShow(Sender: TObject);
var
  S: string;
begin
  S := 'SELECT ID, NAME FROM OPENS';
  if dmA.qryUnits.Filtered then
    Exit;
  dmA.qryUnits.Open;
  dmA.qryUnitW.Filtered := True;
  dmA.qryUnitW.Open;
  dmA.qryCust.SQL.Text := 'SELECT ID, NAME FROM CUSTOMER';
  dmA.qryCust.Open;
  dmA.qryCustF.SQL.Text := GetSql;
  dmA.qryCustF.Open;
  dmA.qryCustW.SQL.Text := 'SELECT ID, NAME FROM CUSTW WHERE ACTIVE = 1';
  dmA.qryCustW.Open;
  dmA.qryOpenArg.Open(
    S);
  dmA.qryOpenNone.Open;
end;

end.
