unit uEmpty;

interface

uses
  System.SysUtils, System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client, cxGrid, cxGridLevel,
  cxGridCustomTableView, cxGridTableView, cxGridDBTableView, cxGraphics;

type
  TfrmEmpty = class(TForm)
    grdEmpty: TcxGrid;
    tvEmpty: TcxGridDBTableView;
    lvlEmpty: TcxGridLevel;
    dsEmpty: TDataSource;
    qryEmpty: TFDQuery;
    qryEmptyORDER_ID: TIntegerField;
    qryEmptyQTY: TIntegerField;
    qryEmptyPRICE: TBCDField;
    qryEmptyA: TCurrencyField;
    qryEmptyB: TCurrencyField;
    qryEmptyC: TCurrencyField;
    procedure qryEmptyCalcFields(DataSet: TDataSet);
  end

var
  frmEmpty: TfrmEmpty;

implementation

{$R *.dfm}

procedure TfrmEmpty.qryEmptyCalcFields(DataSet: TDataSet);
begin
end;

end.
