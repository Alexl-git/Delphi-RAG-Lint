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
    procedure btnOkClick(Sender: TObject);
  end;

resourcestring
  SNoOrder = 'There is no order';

implementation

{$R *.dfm}

procedure TTextMainForm.btnOkClick(Sender: TObject);
begin
  ShowMessage('The order was saved');
  qryOrders.SQL.Text:= 'SELECT PRICE FROM ORDERS';
end;

end.
