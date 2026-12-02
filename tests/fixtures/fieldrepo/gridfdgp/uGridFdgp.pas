unit uGridFdgp;

{ Fixture of tests\fieldrepo\GridWriteTests.dpr (drag-lint 1.63 lane FR3-WRITE, repo write-grid FDGridProvider
  target): an FDGridProvider TFDGPGridTableView with one column (QTY, its editor and width must survive byte for
  byte). The view has no design-time dataset (DataSet is runtime only); its table is the TABLE= part of DescribeKey.
  GridFdgpLoad.dpr compiles and loads it (sources of C:\Projects\FDGridProvider, read only). }

interface

uses
  System.SysUtils, System.Classes, System.Variants, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  cxGraphics, cxControls, cxLookAndFeels, cxLookAndFeelPainters, cxStyles, cxCustomData, cxFilter, cxData,
  cxDataStorage, cxEdit, cxNavigator, cxSpinEdit, cxGridLevel, cxClasses, cxGridCustomView,
  cxGridCustomTableView, cxGridTableView, cxGrid, FDGP.GridView;

type
  TfrmFdgp = class(TForm)
    cxGrid1: TcxGrid;
    fvOrders: TFDGPGridTableView;
    fvOrdersQTY: TFDGPGridColumn;
    cxGrid1Level1: TcxGridLevel;
  end;

var
  frmFdgp: TfrmFdgp;

implementation

{$R *.dfm}

end.
