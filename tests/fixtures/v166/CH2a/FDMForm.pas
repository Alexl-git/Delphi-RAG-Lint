unit FDMForm;

{ CH2a fixture: the form. edtStatus and grdLines bind through the data module (FDMData.dsOrders,
  FDMData.dsLines); the grid view and cboCust bind the local memtable; cboCust lists from dsPick
  (qryPick, CUSTOMERS). }

interface

uses
  System.Classes, Vcl.Forms, Vcl.DBCtrls, Vcl.DBGrids, Data.DB, FireDAC.Comp.Client;

type
  TFDMForm = class(TForm)
    edtStatus: TDBEdit;
    grdLines: TDBGrid;
    cboCust: TDBLookupComboBox;
    mtLocal: TFDMemTable;
    dsLocal: TDataSource;
    qryPick: TFDQuery;
    dsPick: TDataSource;
  end;

var
  FDMFormInst: TFDMForm;

implementation

{$R *.dfm}

end.