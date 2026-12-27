unit uReqBase;
interface
uses System.Classes, Vcl.Forms, Vcl.DBGrids, Vcl.DBCtrls, Data.DB, FireDAC.Comp.Client;
type
  TFReqBase = class(TForm)
    qryA: TFDQuery;
    qryACODE: TStringField; // HIT dfm-required-field-without-control @uReqBase.dfm:5
    qryANOTE: TStringField;
    dsA: TDataSource;
    edNote: TDBEdit;
  private
    qryLog: TFDQuery;
    procedure Fill;
  end;
implementation
{$R *.dfm}
procedure TFReqBase.Fill;
begin
end;
end.
