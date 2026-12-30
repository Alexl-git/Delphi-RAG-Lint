unit uOpen;

interface

uses
  System.SysUtils, System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client, cxGrid, cxGridLevel,
  cxGridCustomTableView, cxGridTableView, cxGridDBTableView, cxGraphics;

type
  TfrmOpen = class(TForm)
    grdOpen: TcxGrid;
    tvOpen: TcxGridDBTableView;
    tvOpenORDER_ID: TcxGridDBColumn;
    tvOpenQTY: TcxGridDBColumn;
    tvOpenPRICE: TcxGridDBColumn;
    tvOpenNET: TcxGridDBColumn;
    tvOpenTAX: TcxGridDBColumn;
    tvOpenAMOUNT: TcxGridDBColumn;
    lvlOpen: TcxGridLevel;
    dsOpen: TDataSource;
    qryOpen: TFDQuery;
    qryOpenORDER_ID: TIntegerField;
    qryOpenORDER_DATE: TDateField;
    qryOpenQTY: TIntegerField;
    qryOpenPRICE: TBCDField;
    qryOpenTAX_RATE: TBCDField;
    qryOpenAMOUNT: TCurrencyField;
    qryOpenNET: TCurrencyField;
    qryOpenTAX: TCurrencyField;
    procedure qryOpenCalcFields(DataSet: TDataSet);
  end

var
  frmOpen: TfrmOpen;

implementation

{$R *.dfm}

procedure TfrmOpen.qryOpenCalcFields(DataSet: TDataSet);
begin
  qryOpenNET.AsCurrency := qryOpenQTY.AsInteger * qryOpenPRICE.AsCurrency;
  qryOpenTAX.AsCurrency := qryOpenNET.AsCurrency * qryOpenTAX_RATE.AsCurrency / 100;
  qryOpenAMOUNT.AsCurrency := qryOpenNET.AsCurrency + qryOpenTAX.AsCurrency;
end;

end.
