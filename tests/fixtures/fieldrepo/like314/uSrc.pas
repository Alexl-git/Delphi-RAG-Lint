unit uSrc;

interface

uses
  System.SysUtils, System.Classes, System.Math, Vcl.Forms, Data.DB, FireDAC.Comp.Client, cxGrid, cxGridLevel,
  cxGridCustomTableView, cxGridTableView, cxGridDBTableView, cxGraphics;

type
  TfrmSrc = class(TForm)
    qryCust: TFDQuery;
    qA: TFDQuery;
    qAORDER_ID: TIntegerField;
    qACUSTOMER_ID: TIntegerField;
    qAQTY: TIntegerField;
    qAPRICE: TBCDField;
    qASTATUS: TSmallintField;
    qANOTE: TStringField;
    qACUST_NAME: TStringField;
    qAAMOUNT: TCurrencyField;
    qAGROSS: TCurrencyField;
    qAREBATE: TCurrencyField;
    dsqA: TDataSource;
    grdqA: TcxGrid;
    tvqA: TcxGridDBTableView;
    tvqAQTY: TcxGridDBColumn;
    tvqAORDER_ID: TcxGridDBColumn;
    tvqAAMOUNT: TcxGridDBColumn;
    tvqAGROSS: TcxGridDBColumn;
    tvqAREBATE: TcxGridDBColumn;
    tvqAPRICE: TcxGridDBColumn;
    tvqACUST_NAME: TcxGridDBColumn;
    lvlqA: TcxGridLevel;
    qB: TFDQuery;
    qBORDER_ID: TIntegerField;
    qBCUSTOMER_ID: TIntegerField;
    qBQTY: TIntegerField;
    qBPRICE: TBCDField;
    qBSTATUS: TSmallintField;
    qBNOTE: TStringField;
    dsqB: TDataSource;
    grdqB: TcxGrid;
    tvqB: TcxGridDBTableView;
    lvlqB: TcxGridLevel;
    procedure qACalcFields(DataSet: TDataSet);
    procedure tvqAPRICECustomDrawCell(Sender: TcxCustomGridTableView; ACanvas: TcxCanvas; AViewInfo: TcxGridTableDataCellViewInfo; var ADone: Boolean);
    procedure qAQTYValidate(Sender: TField);
    procedure qASTATUSGetText(Sender: TField; var Text: string; DisplayText: Boolean);
  end;

var
  frmSrc: TfrmSrc;

implementation

{$R *.dfm}

procedure TfrmSrc.qACalcFields(DataSet: TDataSet);
var
  LQty: Integer;
begin
  LQty := qAQTY.AsInteger;
  // price before rebate
  qAGROSS.AsCurrency := LQty * qAPRICE.AsCurrency;
  if qAGROSS.AsCurrency > 1000 then
    qAREBATE.AsCurrency := RoundTo(qAGROSS.AsCurrency * 0.05, -2)
  else
    qAREBATE.AsCurrency := 0;
  qAAMOUNT.AsCurrency := qAGROSS.AsCurrency - qAREBATE.AsCurrency;
end;

procedure TfrmSrc.qAQTYValidate(Sender: TField);
begin
  if qAQTY.AsInteger < 0 then
    raise Exception.Create('Quantity must not be negative');
end;

procedure TfrmSrc.qASTATUSGetText(Sender: TField; var Text: string; DisplayText: Boolean);
begin
  case qASTATUS.AsInteger of
    0: Text := 'Open';
    1: Text := 'Closed';
  end;
end;

procedure TfrmSrc.tvqAPRICECustomDrawCell(Sender: TcxCustomGridTableView; ACanvas: TcxCanvas; AViewInfo: TcxGridTableDataCellViewInfo; var ADone: Boolean);
begin
  if qAPRICE.AsCurrency > 100 then
    ACanvas.Font.Style := [];
end;

end.
