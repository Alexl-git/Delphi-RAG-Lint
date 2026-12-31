unit uTextMain;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls, Vcl.Controls, Vcl.ComCtrls, Vcl.DBGrids, uTextBase, uTextFrame;

type
  TTextMainForm = class(TTextBaseForm)
    pnlTop: TPanel;
    Label1: TLabel;
    lblPrice: TLabel;
    cbColour: TComboBox;
    grdOrders: TDBGrid;
    colPrice: TcxGridDBColumn;
    sbStatus: TStatusBar;
    fraShip: TAddressFrame;
    fraBill: TAddressFrame;
    qryOrders: TFDQuery;
    qryOrdersQTY: TIntegerField;
    conMain: TFDConnection;
    dlgOpen: TOpenDialog;
  end;

implementation

{$R *.dfm}

end.
