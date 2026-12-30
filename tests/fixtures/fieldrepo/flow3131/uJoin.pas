unit uJoin;

interface

uses
  System.SysUtils, System.Classes, System.Math, Vcl.Forms, Data.DB, FireDAC.Comp.Client, cxGrid, cxGridLevel,
  cxGridCustomTableView, cxGridTableView, cxGridDBTableView, cxGraphics;

type
  TfrmJoin = class(TForm)
    qJ: TFDQuery;
    qJORDER_ID: TIntegerField;
    qJQTY: TIntegerField;
    qJPRICE: TBCDField;
    qJNAME: TStringField;
    dsqJ: TDataSource;
    grdqJ: TcxGrid;
    tvqJ: TcxGridDBTableView;
    lvlqJ: TcxGridLevel;
  end;

var
  frmJoin: TfrmJoin;

implementation

{$R *.dfm}

end.
