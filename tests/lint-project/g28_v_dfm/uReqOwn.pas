unit uReqOwn;
interface
uses System.Classes, Vcl.Forms, Vcl.DBGrids, Vcl.DBCtrls, Data.DB, FireDAC.Comp.Client;
type
  TFReqOwn = class(TForm)
    qryA: TFDQuery;
    qryACODE: TStringField; // OK dfm-required-field-without-control @uReqOwn.dfm:5
    qryANOTE: TStringField;
    dsA: TDataSource;
    edNote: TDBEdit;
  private
    qryLog: TFDQuery;
    procedure Fill;
  end;
implementation
{$R *.dfm}
procedure TFReqOwn.Fill;
begin
  qryA.FieldByName('Code').AsString := 'x';
end;
end.
