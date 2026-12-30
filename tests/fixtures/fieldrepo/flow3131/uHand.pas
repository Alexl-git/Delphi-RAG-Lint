unit uHand;

interface

uses
  System.SysUtils, System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client, cxGrid, cxGridLevel,
  cxGridCustomTableView, cxGridTableView, cxGridDBTableView, cxGraphics;

type
  TfrmHand = class(TForm)
    grdHand: TcxGrid;
    tvHand: TcxGridDBTableView;
    lvlHand: TcxGridLevel;
    dsHand: TDataSource;
    qryHand: TFDQuery;
    qryHandORDER_ID: TIntegerField;
    qryHandQTY: TIntegerField;
    qryHandPRICE: TBCDField;
    qryHandA: TCurrencyField;
    qryHandB: TCurrencyField;
    qryHandC: TCurrencyField;
    procedure qryHandCalcFields(DataSet: TDataSet);
  end

var
  frmHand: TfrmHand;

implementation

{$R *.dfm}

procedure TfrmHand.qryHandCalcFields(DataSet: TDataSet);
begin
  qryHandC.AsCurrency := 1;
  qryHandA.AsCurrency := qryHandB.AsCurrency + qryHandC.AsCurrency;
  qryHandB.AsCurrency := qryHandA.AsCurrency + qryHandC.AsCurrency;
end;

end.
