unit uReqWith;
interface
uses System.Classes, Vcl.Forms, Vcl.DBGrids, Vcl.DBCtrls, Data.DB, FireDAC.Comp.Client;
type
  TFReqWith = class(TForm)
    qryA: TFDQuery;
    qryACODE: TStringField; // OK dfm-required-field-without-control @uReqWith.dfm:5
    qryAEXTRA: TStringField; // HIT dfm-required-field-without-control @uReqWith.dfm:9
    qryANOTE: TStringField;
    dsA: TDataSource;
    edNote: TDBEdit;
  private
    procedure Fill;
  end;
implementation
{$R *.dfm}
procedure TFReqWith.Fill;
begin
  with qryA do
    FieldByName('Code').AsString := 'x';
end;
end.
