unit uTt2;

{ Fixture of tests\autotest\run_v167_TT2.ps1 (drag-lint 1.67 lane TT-2: grid columns for the fields of a dataset
  HOME). memX is a TFDMemTable with no table (home @frmTt2.memX) and one field of every R1 kind: data (NAME, QTY,
  UNITID), calculated (TOTAL), internal calculated (DOUBLED), lookup (UNITNAME, from qryUnits) and aggregate (SUMQ).
  tvX shows three of them (read-grid); tvNew and DBGrid1 have no column (write-grid); tvQry shows QTY of qryItems,
  a query with SQL only (the read-dfm resolver names its table), tvQry2 shows it with no column;
  tvL shows memL, filled by CopyDataSet from qryItems. tvXNAME (home) and tvQryQTY (ITEMS) have an OnGetDisplayText:
  1.67 stored the event code of a table column only; 1.69 (TT-GRID-EVENTS) stores both. }

interface

uses
  System.SysUtils, System.Classes, System.Variants, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Grids, Vcl.DBGrids,
  Data.DB, FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Param, FireDAC.Stan.Error, FireDAC.DatS,
  FireDAC.Phys.Intf, FireDAC.DApt.Intf, FireDAC.Stan.Async, FireDAC.DApt, FireDAC.Comp.DataSet, FireDAC.Comp.Client,
  cxGraphics, cxControls, cxLookAndFeels, cxLookAndFeelPainters, cxStyles, cxCustomData, cxFilter, cxData,
  cxDataStorage, cxEdit, cxNavigator, cxDBData, cxGridLevel, cxClasses, cxGridCustomView, cxGridCustomTableView,
  cxGridTableView, cxGridDBTableView, cxGrid;

type
  TfrmTt2 = class(TForm)
    cxGrid1: TcxGrid;
    tvX: TcxGridDBTableView;
    tvXNAME: TcxGridDBColumn;
    tvXTOTAL: TcxGridDBColumn;
    tvXUNITNAME: TcxGridDBColumn;
    tvL: TcxGridDBTableView;
    tvLQTY: TcxGridDBColumn;
    cxGrid1Level1: TcxGridLevel;
    cxGrid1Level2: TcxGridLevel;
    cxGrid2: TcxGrid;
    tvNew: TcxGridDBTableView;
    tvQry: TcxGridDBTableView;
    tvQryQTY: TcxGridDBColumn;
    tvQry2: TcxGridDBTableView;
    cxGrid2Level1: TcxGridLevel;
    cxGrid2Level2: TcxGridLevel;
    cxGrid2Level3: TcxGridLevel;
    DBGrid1: TDBGrid;
    qryUnits: TFDQuery;
    qryUnitsID: TIntegerField;
    qryUnitsNAME: TStringField;
    qryItems: TFDQuery;
    qryItemsID: TIntegerField;
    qryItemsQTY: TIntegerField;
    memX: TFDMemTable;
    memXNAME: TStringField;
    memXQTY: TIntegerField;
    memXUNITID: TIntegerField;
    memXTOTAL: TFloatField;
    memXDOUBLED: TIntegerField;
    memXUNITNAME: TStringField;
    memXSUMQ: TAggregateField;
    dsX: TDataSource;
    memL: TFDMemTable;
    memLID: TIntegerField;
    memLQTY: TIntegerField;
    dsL: TDataSource;
    dsItems: TDataSource;
  public
    /// <summary>Fills memL from qryItems (never called by the loader: the link is what read-dfm reads).</summary>
    procedure FillCopy;
  published
    procedure tvXNAMEGetDisplayText(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord; var AText: string);
    procedure tvQryQTYGetDisplayText(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord; var AText: string);
  end;

implementation

{$R *.dfm}

procedure TfrmTt2.FillCopy;
begin
  memL.CopyDataSet(qryItems);
end;

procedure TfrmTt2.tvXNAMEGetDisplayText(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord; var AText: string);
begin
  AText := UpperCase(AText);
end;

procedure TfrmTt2.tvQryQTYGetDisplayText(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord; var AText: string);
begin
  AText := '#' + AText;
end;

end.