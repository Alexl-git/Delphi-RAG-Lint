unit uInhBase;

{ Fixture of tests\dltester\areas\v169ttdfmevents (drag-lint 1.69.1 lane TTDFM-INHERIT): the ancestor form. Its column
  tvOrdersQTY has a handler of its own, which a descendant must not replace. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Variants, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Data.DB, FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Param, FireDAC.Stan.Error, FireDAC.DatS,
  FireDAC.Phys.Intf, FireDAC.DApt.Intf, FireDAC.Comp.DataSet, FireDAC.Comp.Client,
  cxGraphics, cxControls, cxLookAndFeels, cxLookAndFeelPainters, cxStyles, cxCustomData, cxFilter, cxData,
  cxDataStorage, cxEdit, cxNavigator, cxDBData, cxGridLevel, cxClasses, cxGridCustomView, cxGridCustomTableView,
  cxGridTableView, cxGridDBTableView, cxGrid;

type
  TfrmInhBase = class(TForm)
    cxGrid1: TcxGrid;
    tvOrders: TcxGridDBTableView;
    tvOrdersQTY: TcxGridDBColumn;
    tvOrdersNOTE: TcxGridDBColumn;
    cxGrid1Level1: TcxGridLevel;
    memOrders: TFDMemTable;
    memOrdersQTY: TIntegerField;
    memOrdersNOTE: TStringField;
    memOrdersTOTAL: TIntegerField;
    dsOrders: TDataSource;
    procedure tvOrdersQTYGetDisplayText(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord; var AText: string);
  end;

implementation

{$R *.dfm}

procedure TfrmInhBase.tvOrdersQTYGetDisplayText(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord;
  var AText: string);
begin
  AText := 'ancestor ' + AText;
end;

end.
