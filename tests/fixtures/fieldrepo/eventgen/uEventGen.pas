unit uEventGen;

{ Fixture of tests\fieldrepo\EventGenTests.dpr (drag-lint 1.61 lane FR2-EVENTS, repo gen-events): a table view whose
  columns show QTY (no event), PRICE (OnGetDisplayText assigned by hand: never replaced), NOTE and ID, a banded view
  with a QTY column, and the dataset with the four fields the handler macros name. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Variants, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Data.DB, FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Param, FireDAC.Stan.Error, FireDAC.DatS,
  FireDAC.Phys.Intf, FireDAC.DApt.Intf, FireDAC.Comp.DataSet, FireDAC.Comp.Client,
  cxGraphics, cxControls, cxLookAndFeels, cxLookAndFeelPainters, cxStyles, cxCustomData, cxFilter, cxData,
  cxDataStorage, cxEdit, cxNavigator, cxDBData, cxGridLevel, cxClasses, cxGridCustomView, cxGridCustomTableView,
  cxGridTableView, cxGridDBTableView, cxGridBandedTableView, cxGridDBBandedTableView, cxGrid;

type
  TfrmEvents = class(TForm)
    cxGrid1: TcxGrid;
    tvOrders: TcxGridDBTableView;
    tvOrdersQTY: TcxGridDBColumn;
    tvOrdersPRICE: TcxGridDBColumn;
    tvOrdersNOTE: TcxGridDBColumn;
    tvOrdersID: TcxGridDBColumn;
    cxGrid1Level1: TcxGridLevel;
    cxGrid2: TcxGrid;
    bvOrders: TcxGridDBBandedTableView;
    bvOrdersQTY: TcxGridDBBandedColumn;
    cxGrid2Level1: TcxGridLevel;
    memOrders: TFDMemTable;
    memOrdersID: TIntegerField;
    memOrdersQTY: TIntegerField;
    memOrdersPRICE: TFloatField;
    memOrdersNOTE: TStringField;
    dsOrders: TDataSource;
    procedure tvOrdersPRICEGetDisplayText(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord;
      var AText: string);
  public
    /// <summary>What the handlers did, blank-separated.</summary>
    Calls: string;
  end;

var
  frmEvents: TfrmEvents;

implementation

{$R *.dfm}

procedure TfrmEvents.tvOrdersPRICEGetDisplayText(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord;
  var AText: string);
begin
  AText := 'hand';
end;

end.