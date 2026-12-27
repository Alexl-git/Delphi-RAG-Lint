unit uReqView;
interface
uses System.Classes, Vcl.Forms, Vcl.DBGrids, Vcl.DBCtrls, Data.DB, FireDAC.Comp.Client;
type
  TFReqView = class(TForm)
    qryA: TFDQuery;
    qryACODE: TStringField; // OK dfm-required-field-without-control @uReqView.dfm:5
    qryANOTE: TStringField;
    dsA: TDataSource;
    grd: TDBGrid;
  private
    qryLog: TFDQuery;
    procedure Fill;
  end;
implementation
{$R *.dfm}
procedure TFReqView.Fill;
begin
  qryA.First;
end;
end.
