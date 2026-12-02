unit uEventGenFdgp;

{ Fixture of tests\fieldrepo\EventGenTests.dpr cases FG* (drag-lint 1.64 lane FR-TAILS, repo gen-events into an
  FDGridProvider TFDGPGridTableView): a provider view whose columns show QTY (no event), PRICE (OnGetDisplayText
  assigned by hand: never replaced), NOTE and ID. The view has no design-time dataset; its table is the TABLE= part of
  DescribeKey. EventGenFdgpLoad.dpr compiles and loads it (sources of C:\Projects\FDGridProvider, read only). }

interface

uses
  System.SysUtils, System.Classes, System.Variants, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  cxGraphics, cxControls, cxLookAndFeels, cxLookAndFeelPainters, cxStyles, cxCustomData, cxFilter, cxData,
  cxDataStorage, cxEdit, cxNavigator, cxGridLevel, cxClasses, cxGridCustomView,
  cxGridCustomTableView, cxGridTableView, cxGrid, FDGP.GridView;

type
  TfrmEventsFdgp = class(TForm)
    cxGrid1: TcxGrid;
    fvOrders: TFDGPGridTableView;
    fvOrdersQTY: TFDGPGridColumn;
    fvOrdersPRICE: TFDGPGridColumn;
    fvOrdersNOTE: TFDGPGridColumn;
    fvOrdersID: TFDGPGridColumn;
    cxGrid1Level1: TcxGridLevel;
    procedure fvOrdersPRICEGetDisplayText(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord;
      var AText: string);
  end;

var
  frmEventsFdgp: TfrmEventsFdgp;

implementation

{$R *.dfm}

procedure TfrmEventsFdgp.fvOrdersPRICEGetDisplayText(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord;
  var AText: string);
begin
  AText := 'hand';
end;

end.
