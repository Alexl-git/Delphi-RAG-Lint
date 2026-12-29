unit uOrderForm;

/// <summary>Dialog for one order and its items.</summary>

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  uCustomers,
  uOrders;

type
  /// <summary>Edits a copy of the order; the original changes only on OK.</summary>
  TfrmOrder = class(TForm)
    lblCustomer: TLabel;
    lblDate: TLabel;
    dtpDate: TDateTimePicker;
    chkPaid: TCheckBox;
    lvItems: TListView;
    lblProduct: TLabel;
    edtProduct: TEdit;
    lblQuantity: TLabel;
    edtQuantity: TEdit;
    lblPrice: TLabel;
    edtPrice: TEdit;
    btnAddItem: TButton;
    btnRemoveItem: TButton;
    lblTotal: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure btnAddItemClick(Sender: TObject);
    procedure btnRemoveItemClick(Sender: TObject);
  private
    FCustomer: TCustomer;
    FOrder: TOrder;
    procedure RefreshItems;
  public
    /// <summary>Shows the dialog.</summary>
    /// <param name="AOwner">Parent form.</param>
    /// <param name="ACustomer">Customer of the order.</param>
    /// <param name="AOrder">The order; changed only when the result is True.</param>
    /// <returns>True when the user pressed OK.</returns>
    class function Execute(AOwner: TComponent; ACustomer: TCustomer; AOrder: TOrder): Boolean;
  end;

implementation

{$R *.dfm}

uses
  System.SysUtils,
  Vcl.Dialogs,
  uModelTypes;

class function TfrmOrder.Execute(AOwner: TComponent; ACustomer: TCustomer; AOrder: TOrder): Boolean;
var
  Dialog: TfrmOrder;
begin
  Dialog := TfrmOrder.Create(AOwner);
  try
    Dialog.FCustomer := ACustomer;
    Dialog.FOrder := TOrder.Create;
    try
      Dialog.FOrder.Assign(AOrder);
      Dialog.lblCustomer.Caption := ACustomer.DisplayName;
      Dialog.dtpDate.Date := AOrder.OrderDate;
      Dialog.chkPaid.Checked := AOrder.Paid;
      Dialog.RefreshItems;
      Result := Dialog.ShowModal = mrOk;
      if not Result then
        Exit;
      Dialog.FOrder.OrderDate := Dialog.dtpDate.Date;
      Dialog.FOrder.Paid := Dialog.chkPaid.Checked;
      AOrder.Assign(Dialog.FOrder);
    finally
      Dialog.FOrder.Free;
    end;
  finally
    Dialog.Free;
  end;
end;

procedure TfrmOrder.RefreshItems;
var
  Row: TListItem;
begin
  lvItems.Items.BeginUpdate;
  try
    lvItems.Items.Clear;
    for var Item in FOrder.Items do
    begin
      Row := lvItems.Items.Add;
      Row.Caption := Item.Product;
      Row.SubItems.Add(IntToStr(Item.Quantity));
      Row.SubItems.Add(MoneyText(Item.Price));
      Row.SubItems.Add(MoneyText(Item.LineTotal));
    end;
  finally
    lvItems.Items.EndUpdate;
  end;
  lblTotal.Caption := 'Total after discount: ' + MoneyText(FOrder.DiscountedTotal(FCustomer.Grade));
end;

procedure TfrmOrder.btnAddItemClick(Sender: TObject);
var
  Quantity: Integer;
  Price: Currency;
begin
  if (Trim(edtProduct.Text) = '') or not TryStrToInt(edtQuantity.Text, Quantity) or (Quantity < 1) or
    not TryStrToCurr(edtPrice.Text, Price) then
  begin
    ShowMessage('Please enter an article, a quantity of at least 1 and a price.');
    Exit;
  end;
  FOrder.AddItem(Trim(edtProduct.Text), Quantity, Price);
  edtProduct.Clear;
  edtQuantity.Clear;
  edtPrice.Clear;
  edtProduct.SetFocus;
  RefreshItems;
end;

procedure TfrmOrder.btnRemoveItemClick(Sender: TObject);
begin
  if not Assigned(lvItems.Selected) then
    Exit;
  FOrder.Items.Delete(lvItems.Selected.Index);
  RefreshItems;
end;

end.
