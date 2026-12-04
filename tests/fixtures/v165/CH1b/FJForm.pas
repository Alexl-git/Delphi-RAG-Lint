unit FJForm;

{ CH1b fixture: the form. edtStatus and colStatus show ORDERS.STATUS through dsOrders;
  edtCustStatus shows CUSTOMERS.STATUS (not on the journey); edtLoose binds STATUS through a
  data source this index does not declare (dataset not resolved). }

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls, Vcl.DBCtrls, cxGrid, cxGridDBTableView, FJData;

type
  TFJForm = class(TForm)
    edtStatus: TDBEdit;
    edtCustStatus: TDBEdit;
    edtLoose: TDBEdit;
    lblStatus: TLabel;
    grdOrders: TcxGrid;
    tvOrders: TcxGridDBTableView;
    colStatus: TcxGridDBColumn;
    btnClose: TButton;
    procedure btnCloseClick(Sender: TObject);
  public
    procedure ShowStatus;
    procedure TouchCustomer;
  end;

implementation

{$R *.dfm}

procedure TFJForm.btnCloseClick(Sender: TObject);
begin
  FJDataMod.qryOrders.Edit;
  FJDataMod.qryOrdersSTATUS.AsString:= 'C';
  FJDataMod.qryOrders.Post;
end;

procedure TFJForm.ShowStatus;
begin
  lblStatus.Caption:= FJDataMod.qryOrders.FieldByName('STATUS').AsString;
end;

procedure TFJForm.TouchCustomer;
begin
  FJDataMod.tblCust.FieldByName('STATUS').AsString:= 'X';
end;

end.