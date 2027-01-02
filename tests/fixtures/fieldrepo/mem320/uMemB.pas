unit uMemB;

interface

uses
  System.SysUtils, System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client, cxGrid, cxGridLevel,
  cxGridCustomTableView, cxGridTableView, cxGridDBTableView, cxGraphics;

type
  TfrmMemB = class(TForm)
    memB: TFDMemTable;
    memBRID: TIntegerField;
    memBSTATUS: TIntegerField;
    memBQTY: TStringField;
    memBEXTRA: TIntegerField;
    memC: TFDMemTable;
    memCRID: TIntegerField;
    memCOTHER: TIntegerField;
    memEmpty: TFDMemTable;
    dsq: TDataSource;
    grd: TcxGrid;
    tvMemB: TcxGridDBTableView;
    tvMemBSTATUS: TcxGridDBColumn;
    tvMemBQTY: TcxGridDBColumn;
    lvl: TcxGridLevel;
  end;

var
  frmMemB: TfrmMemB;

implementation

{$R *.dfm}

end.
