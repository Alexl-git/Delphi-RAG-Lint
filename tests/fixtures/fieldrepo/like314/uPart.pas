unit uPart;

interface

uses
  System.SysUtils, System.Classes, System.Math, Vcl.Forms, Data.DB, FireDAC.Comp.Client, cxGrid, cxGridLevel,
  cxGridCustomTableView, cxGridTableView, cxGridDBTableView, cxGraphics;

type
  TfrmPart = class(TForm)
    qryCust: TFDQuery;
    qP: TFDQuery;
    qPORDER_ID: TIntegerField;
    dsqP: TDataSource;
    grdqP: TcxGrid;
    tvqP: TcxGridDBTableView;
    lvlqP: TcxGridLevel;
  end;

var
  frmPart: TfrmPart;

implementation

{$R *.dfm}

end.
