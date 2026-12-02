unit uCust;

interface

uses
  System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client, cxGrid, cxGridDBTableView;

type
  TfrmCust = class(TForm)
    qryCust: TFDQuery;
    qryCustID: TIntegerField;
    qryCustNAME: TStringField;
    qryCustCODE: TStringField;
    qryCustREGION: TStringField;
    qryCustGONE: TStringField;
    qryCustCALCX: TStringField;
    qryCustCITYNAME: TStringField;
    qryCity: TFDQuery;
    qryOrders: TFDQuery;
    qryOrdersORDER_NO: TIntegerField;
    dsOrders: TDataSource;
    qryInv: TFDQuery;
    qryInvCUSTNAME: TStringField;
    qryInvAMOUNT: TFloatField;
    qryBad: TFDQuery;
    dsBad: TDataSource;
    qryFree: TFDQuery;
    qryFreeX: TStringField;
    dsExt: TDataSource;
    cxGrid1: TcxGrid;
    cxGrid1DBTableView1: TcxGridDBTableView;
    cxGrid1DBTableView1ORDER_NO: TcxGridDBColumn;
    cxGrid1DBTableView1NEWCOL: TcxGridDBColumn;
    cxGrid1DBTableView1NOTAB: TcxGridDBColumn;
    cxGrid1DBTableView1QTY: TcxGridDBColumn;
    cxGrid1DBTableView1REF: TcxGridDBColumn;
    cxGrid1DBTableView1REFOK: TcxGridDBColumn;
    cxGrid1DBTableView2: TcxGridDBTableView;
    cxGrid1DBTableView2BADCOL: TcxGridDBColumn;
    cxGrid1DBTableView3: TcxGridDBTableView;
    cxGrid1DBTableView3EXTCOL: TcxGridDBColumn;
  end;

var
  frmCust: TfrmCust;

implementation

{$R *.dfm}

end.
