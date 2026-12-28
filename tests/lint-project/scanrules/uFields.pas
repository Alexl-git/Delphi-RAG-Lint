unit uFields;

interface

uses
  Vcl.Forms, Data.DB, Datasnap.DBClient;

type
  TDataForm = class(TForm)
    Orders: TClientDataSet;
    OrdersNAME: TStringField;
    OrdersDAY: TDateTimeField;
    OrdersDONE: TBooleanField;
    OrdersAMOUNT: TFloatField;
    Free: TClientDataSet;
    Built: TClientDataSet;
    BuiltNAME: TStringField;
  private
    procedure ReadUnknown;
    procedure ReadWrong;
  end;

implementation

{$R *.dfm}

procedure TDataForm.ReadUnknown;
var
  Extra: TStringField;
  Text: string;
begin
  Text := Orders.FieldByName('CITY').AsString; // HIT
  Text := Orders.FieldByName('name').AsString;
  if Orders.FindField('CITY') <> nil then
    Exit;
  Text := Free.FieldByName('CITY').AsString;
  Extra := TStringField.Create(Self);
  Extra.FieldName := 'CITY';
  Extra.DataSet := Built;
  Text := Built.FieldByName('CITY').AsString;
end;

procedure TDataForm.ReadWrong;
var
  Number: Integer;
  Day: TDateTime;
begin
  Number := OrdersDAY.AsInteger; // WRONG
  Number := Orders.FieldByName('DONE').AsInteger; // WRONG
  Day := OrdersDAY.AsDateTime;
  Number := OrdersAMOUNT.AsInteger;
  Number := OrdersNAME.AsInteger;
end;

end.
