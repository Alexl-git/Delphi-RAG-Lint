unit uReqGrid;
interface
uses System.Classes, Vcl.Forms, Vcl.DBGrids, Vcl.DBCtrls, Data.DB, FireDAC.Comp.Client;
type
  TFReqGrid = class(TForm)
    qryA: TFDQuery;
    qryACODE: TStringField; // HIT dfm-required-field-without-control @uReqGrid.dfm:5
    qryANOTE: TStringField;
    dsA: TDataSource;
    grd: TDBGrid;
  private
    qryLog: TFDQuery;
    procedure Fill;
  end;
implementation
{$R *.dfm}
procedure TFReqGrid.Fill;
begin
  qryA.Append;
end;
end.
