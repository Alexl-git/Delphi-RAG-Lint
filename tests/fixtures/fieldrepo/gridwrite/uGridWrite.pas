unit uGridWrite;

{ Fixture of tests\fieldrepo\GridWriteTests.dpr (drag-lint 1.60 lane FR-WRITE, repo write-grid): a table view with
  one column (QTY, its editor and width must survive byte for byte), a TDBGrid with one persistent column (ID), a
  TDBGrid without persistent columns, and a dataset with data, calculated and lookup fields. }

interface

uses
  System.SysUtils, System.Classes, System.Variants, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Grids, Vcl.DBGrids,
  Data.DB, FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Param, FireDAC.Stan.Error, FireDAC.DatS,
  FireDAC.Phys.Intf, FireDAC.DApt.Intf, FireDAC.Comp.DataSet, FireDAC.Comp.Client,
  cxGraphics, cxControls, cxLookAndFeels, cxLookAndFeelPainters, cxStyles, cxCustomData, cxFilter, cxData,
  cxDataStorage, cxEdit, cxNavigator, cxDBData, cxSpinEdit, cxGridLevel, cxClasses, cxGridCustomView,
  cxGridCustomTableView, cxGridTableView, cxGridDBTableView, cxGrid;

type
  TfrmWrite = class(TForm)
    cxGrid1: TcxGrid;
    tvOrders: TcxGridDBTableView;
    tvOrdersQTY: TcxGridDBColumn;
    cxGrid1Level1: TcxGridLevel;
    DBGrid1: TDBGrid;
    DBGrid2: TDBGrid;
    memOrders: TFDMemTable;
    memOrdersID: TIntegerField;
    memOrdersQTY: TIntegerField;
    memOrdersPRICE: TFloatField;
    memOrdersTOTAL: TFloatField;
    memOrdersSTATUS_ID: TIntegerField;
    memOrdersSTATUS_NAME: TStringField;
    memStatus: TFDMemTable;
    memStatusID: TIntegerField;
    memStatusNAME: TStringField;
    dsOrders: TDataSource;
  public
    /// <summary>What the handlers did, blank-separated.</summary>
    Calls: string;
  end;

var
  frmWrite: TfrmWrite;

implementation

{$R *.dfm}

end.
