unit uHalf;

interface

uses
  System.SysUtils, System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client, cxGrid, cxGridLevel,
  cxGridCustomTableView, cxGridTableView, cxGridDBTableView, cxGraphics;

type
  TfrmHalf = class(TForm)
    grdHalf: TcxGrid;
    tvHalf: TcxGridDBTableView;
    tvHalfORDER_ID: TcxGridDBColumn;
    lvlHalf: TcxGridLevel;
    dsHalf: TDataSource;
    qryHalf: TFDQuery;
    qryHalfORDER_ID: TIntegerField;
    qryHalfORDER_DATE: TDateField;
    qryHalfQTY: TIntegerField;
    qryHalfPRICE: TBCDField;
    qryHalfTAX_RATE: TBCDField;
    qryHalfAMOUNT: TCurrencyField;
    procedure qryHalfCalcFields(DataSet: TDataSet);
  end

var
  frmHalf: TfrmHalf;

implementation

{$R *.dfm}

procedure TfrmHalf.qryHalfCalcFields(DataSet: TDataSet);
begin
  qryHalfAMOUNT.AsCurrency := qryHalfNET.AsCurrency + qryHalfTAX.AsCurrency;
end;

end.
