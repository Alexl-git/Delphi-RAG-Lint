unit uOne;

interface

uses
  System.SysUtils, System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client, cxGrid, cxGridLevel,
  cxGridCustomTableView, cxGridTableView, cxGridDBTableView, cxGraphics;

type
  TfrmOne = class(TForm)
    grdOne: TcxGrid;
    tvOne: TcxGridDBTableView;
    lvlOne: TcxGridLevel;
    dsOne: TDataSource;
    qryOne: TFDQuery;
    qryOneORDER_ID: TIntegerField;
    qryOneQTY: TIntegerField;
    qryOnePRICE: TBCDField;
    qryOneA: TCurrencyField;
    qryOneB: TCurrencyField;
    qryOneC: TCurrencyField;
    procedure qryOneCalcFields(DataSet: TDataSet);
  end

var
  frmOne: TfrmOne;

implementation

{$R *.dfm}

procedure TfrmOne.qryOneCalcFields(DataSet: TDataSet);
begin
  qryOneC.AsCurrency := qryOneQTY.AsInteger * 2;
  qryOneA.AsCurrency := qryOneB.AsCurrency + qryOneC.AsCurrency;
end;

end.
