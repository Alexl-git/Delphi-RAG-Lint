unit uNew;

interface

uses
  System.SysUtils, System.Classes, System.Math, Vcl.Forms, Data.DB, FireDAC.Comp.Client, cxGrid, cxGridLevel,
  cxGridCustomTableView, cxGridTableView, cxGridDBTableView, cxGraphics;

type
  TfrmNew = class(TForm)
    qryCust: TFDQuery;
    qN: TFDQuery;
    dsqN: TDataSource;
    grdqN: TcxGrid;
    tvqN: TcxGridDBTableView;
    lvlqN: TcxGridLevel;
  end;

var
  frmNew: TfrmNew;

implementation

{$R *.dfm}

end.
