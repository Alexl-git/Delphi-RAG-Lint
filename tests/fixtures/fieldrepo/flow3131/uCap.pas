unit uCap;

interface

uses
  System.SysUtils, System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client, cxGrid, cxGridLevel,
  cxGridCustomTableView, cxGridTableView, cxGridDBTableView, cxGraphics;

type
  TfrmCap = class(TForm)
    grdCap: TcxGrid;
    tvCap: TcxGridDBTableView;
    tvCapORDER_ID: TcxGridDBColumn;
    lvlCap: TcxGridLevel;
    dsCap: TDataSource;
    qryCap: TFDQuery;
    qryCapORDER_ID: TIntegerField;
    qryCapQTY: TIntegerField;
  end

var
  frmCap: TfrmCap;

implementation

{$R *.dfm}

end.
