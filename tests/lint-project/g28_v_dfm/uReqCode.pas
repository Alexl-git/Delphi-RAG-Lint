unit uReqCode;
interface
uses System.Classes, Vcl.Forms, Vcl.DBGrids, Vcl.DBCtrls, Data.DB, FireDAC.Comp.Client;
type
  TFReqCode = class(TForm)
    qryA: TFDQuery;
    qryACODE: TStringField; // HIT dfm-required-field-without-control @uReqCode.dfm:5
    qryANOTE: TStringField;
    dsA: TDataSource;
    edNote: TDBEdit;
  private
    qryLog: TFDQuery;
    procedure Fill;
  end;
implementation
{$R *.dfm}
procedure TFReqCode.Fill;
begin
  qryLog.FieldByName('Code').AsString := 'x';
end;
end.
