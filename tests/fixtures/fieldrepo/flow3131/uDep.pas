unit uDep;

interface

uses
  System.SysUtils, System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client, cxGrid, cxGridLevel,
  cxGridCustomTableView, cxGridTableView, cxGridDBTableView, cxGraphics;

type
  TfrmDep = class(TForm)
    grdDep: TcxGrid;
    tvDep: TcxGridDBTableView;
    tvDepORDER_ID: TcxGridDBColumn;
    lvlDep: TcxGridLevel;
    dsDep: TDataSource;
    qryDep: TFDQuery;
    qryDepORDER_ID: TIntegerField;
    qryDepORDER_DATE: TDateField;
    qryDepQTY: TIntegerField;
    qryDepPRICE: TBCDField;
    qryDepTAX_RATE: TBCDField;
    qryDepDISCOUNTED: TCurrencyField;
    procedure qryDepCalcFields(DataSet: TDataSet);
  end

var
  frmDep: TfrmDep;

implementation

{$R *.dfm}

procedure TfrmDep.qryDepCalcFields(DataSet: TDataSet);
begin
  qryDepDISCOUNTED.AsCurrency := qryDepAMOUNT.AsCurrency * 0.9;
end;

end.
