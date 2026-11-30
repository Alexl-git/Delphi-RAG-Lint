unit uGridPlace;

{ Fixture of tests\fieldrepo\GridWriteTests.dpr (drag-lint 1.61 lane FR2-VIEWS-W, repo write-grid on banded and layout
  views): a banded view with one band and one column in it, a layout view with a root group, one group in it and one
  item, and a dataset with three fields. }

interface

uses
  System.SysUtils, System.Classes, System.Variants, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Data.DB, FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Param, FireDAC.Stan.Error, FireDAC.DatS,
  FireDAC.Phys.Intf, FireDAC.DApt.Intf, FireDAC.Comp.DataSet, FireDAC.Comp.Client,
  cxGraphics, cxControls, cxLookAndFeels, cxLookAndFeelPainters, cxStyles, cxCustomData, cxFilter, cxData,
  cxDataStorage, cxEdit, cxNavigator, cxDBData, cxGridLevel, cxClasses, cxGridCustomView,
  cxGridCustomTableView, cxGridTableView, cxGridBandedTableView, cxGridDBBandedTableView, cxGridCustomLayoutView,
  cxGridLayoutView, cxGridDBLayoutView, dxLayoutContainer, cxGrid;

type
  TfrmPlace = class(TForm)
    cxGrid1: TcxGrid;
    bvOrders: TcxGridDBBandedTableView;
    bvOrdersID: TcxGridDBBandedColumn;
    lvOrders: TcxGridDBLayoutView;
    lvOrdersID: TcxGridDBLayoutViewItem;
    lvOrdersGroup_Root: TdxLayoutGroup;
    lvOrdersGroup1: TdxLayoutGroup;
    lvOrdersLayoutItem1: TcxGridLayoutItem;
    cxGrid1Level1: TcxGridLevel;
    cxGrid1Level2: TcxGridLevel;
    memOrders: TFDMemTable;
    memOrdersID: TIntegerField;
    memOrdersQTY: TIntegerField;
    memOrdersNOTE: TStringField;
    dsOrders: TDataSource;
  end;

var
  frmPlace: TfrmPlace;

implementation

{$R *.dfm}

end.