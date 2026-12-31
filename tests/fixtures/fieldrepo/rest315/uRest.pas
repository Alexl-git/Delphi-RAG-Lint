unit uRest;

interface

uses
  System.Classes, Data.DB, Vcl.Forms, Vcl.Grids, Vcl.DBGrids, cxGrid, cxGridLevel, cxGridDBTableView, FireDAC.Comp.Client;

type
  TfrmRest = class(TForm)
    grdParts: TDBGrid;
    grdNew: TDBGrid;
    grdCx: TcxGrid;
    vwCx: TcxGridDBTableView;
    levCx: TcxGridLevel;
    qryParts: TFDQuery;
    qryPartsLOT: TIntegerField;
    dsParts: TDataSource;
    qryAll: TFDQuery;
    dsAll: TDataSource;
  end;

implementation

{$R *.dfm}

end.
