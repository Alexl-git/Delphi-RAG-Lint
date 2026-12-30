unit uHist;

interface

uses
  System.SysUtils, System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client, cxGrid, cxGridLevel,
  cxGridCustomTableView, cxGridTableView, cxGridDBTableView, cxGraphics;

type
  TfrmHist = class(TForm)
    grdHist: TcxGrid;
    tvHist: TcxGridDBTableView;
    tvHistORDER_ID: TcxGridDBColumn;
    lvlHist: TcxGridLevel;
    dsHist: TDataSource;
    qryHist: TFDQuery;
    qryHistORDER_ID: TIntegerField;
    qryHistORDER_DATE: TDateField;
    qryHistQTY: TIntegerField;
  end

var
  frmHist: TfrmHist;

implementation

{$R *.dfm}

end.
