unit uTgt;

interface

uses
  System.SysUtils, System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client, cxGrid, cxGridLevel,
  cxGridCustomTableView, cxGridTableView, cxGridDBTableView, cxGraphics;

type
  TfrmTgt = class(TForm)
    grdTgt: TcxGrid;
    tvTgt: TcxGridDBTableView;
    lvlTgt: TcxGridLevel;
    dsTgt: TDataSource;
    qryTgt: TFDQuery;
    qryTgtORDER_ID: TIntegerField;
    qryTgtQTY: TIntegerField;
    qryTgtPRICE: TBCDField;
  end

var
  frmTgt: TfrmTgt;

implementation

{$R *.dfm}

end.
