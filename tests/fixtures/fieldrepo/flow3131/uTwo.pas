unit uTwo;

interface

uses
  System.SysUtils, System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client, cxGrid, cxGridLevel,
  cxGridCustomTableView, cxGridTableView, cxGridDBTableView, cxGraphics;

type
  TfrmTwo = class(TForm)
    grdTwo: TcxGrid;
    tvTwo: TcxGridDBTableView;
    lvlTwo: TcxGridLevel;
    dsTwo: TDataSource;
    qryTwo: TFDQuery;
    qryTwoORDER_ID: TIntegerField;
    qryTwoQTY: TIntegerField;
    qryTwoPRICE: TBCDField;
    qryTwoB: TCurrencyField;
    qryTwoA: TCurrencyField;
    qryTwoC: TCurrencyField;
    procedure qryTwoCalcFields(DataSet: TDataSet);
  end

var
  frmTwo: TfrmTwo;

implementation

{$R *.dfm}

procedure TfrmTwo.qryTwoCalcFields(DataSet: TDataSet);
begin
  qryTwoC.AsCurrency := qryTwoQTY.AsInteger * 2;
  qryTwoB.AsCurrency := qryTwoA.AsCurrency + qryTwoC.AsCurrency;
end;

end.
