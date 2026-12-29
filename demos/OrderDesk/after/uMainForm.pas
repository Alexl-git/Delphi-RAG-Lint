unit uMainForm;

/// <summary>Main window: customers on the left, the orders of the selected one on the right.</summary>

interface

uses
  Winapi.Messages,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.ComCtrls,
  Vcl.ExtCtrls,
  Vcl.StdCtrls,
  Vcl.Menus,
  Vcl.Dialogs,
  uStore,
  uSettings,
  uCustomers,
  uOrders;

type
  /// <summary>Main form. Owns the data store and the settings.</summary>
  TfrmMain = class(TForm)
    mnuMain: TMainMenu;
    mnuFile: TMenuItem;
    mnuSave: TMenuItem;
    mnuExport: TMenuItem;
    mnuFileLine: TMenuItem;
    mnuExit: TMenuItem;
    mnuCustomers: TMenuItem;
    mnuNewCustomer: TMenuItem;
    mnuEditCustomer: TMenuItem;
    mnuDeleteCustomer: TMenuItem;
    mnuOrders: TMenuItem;
    mnuNewOrder: TMenuItem;
    mnuEditOrder: TMenuItem;
    mnuDeleteOrder: TMenuItem;
    mnuReports: TMenuItem;
    mnuSalesReport: TMenuItem;
    mnuPrint: TMenuItem;
    mnuTools: TMenuItem;
    mnuSettings: TMenuItem;
    mnuHelp: TMenuItem;
    mnuManual: TMenuItem;
    mnuAbout: TMenuItem;
    pnlButtons: TPanel;
    btnNewOrder: TButton;
    btnEditOrder: TButton;
    btnDeleteOrder: TButton;
    btnReport: TButton;
    btnPrint: TButton;
    lstCustomers: TListBox;
    splCustomers: TSplitter;
    lvOrders: TListView;
    barStatus: TStatusBar;
    tmrAutoSave: TTimer;
    dlgExport: TSaveDialog;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure lstCustomersClick(Sender: TObject);
    procedure lvOrdersDblClick(Sender: TObject);
    procedure mnuSaveClick(Sender: TObject);
    procedure mnuExportClick(Sender: TObject);
    procedure mnuExitClick(Sender: TObject);
    procedure mnuNewCustomerClick(Sender: TObject);
    procedure mnuEditCustomerClick(Sender: TObject);
    procedure mnuDeleteCustomerClick(Sender: TObject);
    procedure btnNewOrderClick(Sender: TObject);
    procedure btnEditOrderClick(Sender: TObject);
    procedure btnDeleteOrderClick(Sender: TObject);
    procedure btnReportClick(Sender: TObject);
    procedure btnPrintClick(Sender: TObject);
    procedure mnuSettingsClick(Sender: TObject);
    procedure mnuManualClick(Sender: TObject);
    procedure mnuAboutClick(Sender: TObject);
    procedure tmrAutoSaveTimer(Sender: TObject);
  private
    FStore: TDataStore;
    FSettings: TSettings;
    procedure WMStoreChanged(var AMessage: TMessage); message WM_STORE_CHANGED;
    procedure ApplySettings;
    procedure RefreshCustomers;
    procedure RefreshOrders;
    procedure RefreshStatus;
    function SelectedCustomer: TCustomer;
    function SelectedOrder: TOrder;
  end;

var
  frmMain: TfrmMain;

implementation

{$R *.dfm}

uses
  System.SysUtils,
  System.UITypes,
  uModelTypes,
  uReport,
  uExport,
  uCustomerForm,
  uOrderForm,
  uSettingsForm,
  uReportForm;

const
  MillisecondsPerMinute = 60000;
  DataFile = 'orderdesk.dat';
  SettingsFile = 'orderdesk.ini';

procedure TfrmMain.FormCreate(Sender: TObject);
begin
  FSettings := TSettings.Create(DefaultDataFolder + SettingsFile);
  FSettings.Load;
  FStore := TDataStore.Create(DefaultDataFolder + DataFile);
  FStore.Load;
  FStore.NotifyWindow := Handle;
  ApplySettings;
  RefreshCustomers;
end;

procedure TfrmMain.FormDestroy(Sender: TObject);
begin
  if FStore.Modified then
    FStore.Save;
  FStore.Free;
  FSettings.Free;
end;

procedure TfrmMain.ApplySettings;
begin
  Caption := 'Order Desk - ' + FSettings.CompanyName;
  tmrAutoSave.Enabled := False;
  if FSettings.AutoSaveMinutes > 0 then
  begin
    tmrAutoSave.Interval := FSettings.AutoSaveMinutes * MillisecondsPerMinute;
    tmrAutoSave.Enabled := True;
  end;
end;

procedure TfrmMain.WMStoreChanged(var AMessage: TMessage);
begin
  inherited;
  RefreshCustomers;
end;

procedure TfrmMain.RefreshCustomers;
var
  Selected: Integer;
begin
  Selected := lstCustomers.ItemIndex;
  lstCustomers.Items.BeginUpdate;
  try
    lstCustomers.Items.Clear;
    for var Customer in FStore.Customers do
      lstCustomers.Items.AddObject(Customer.DisplayName, Customer);
  finally
    lstCustomers.Items.EndUpdate;
  end;
  if (Selected < 0) or (Selected >= lstCustomers.Items.Count) then
    Selected := 0;
  lstCustomers.ItemIndex := Selected;
  RefreshOrders;
end;

procedure TfrmMain.RefreshOrders;
const
  State: array[Boolean] of string = ('open', 'paid');
var
  Customer: TCustomer;
  Row: TListItem;
begin
  Customer := SelectedCustomer;
  lvOrders.Items.BeginUpdate;
  try
    lvOrders.Items.Clear;
    if Assigned(Customer) then
      for var Order in FStore.Orders do
        if Order.CustomerId = Customer.Id then
        begin
          Row := lvOrders.Items.Add;
          Row.Caption := IntToStr(Order.Id);
          Row.SubItems.Add(DateToStr(Order.OrderDate));
          Row.SubItems.Add(MoneyText(Order.DiscountedTotal(Customer.Grade)));
          Row.SubItems.Add(State[Order.Paid]);
          Row.Data := Order;
        end;
  finally
    lvOrders.Items.EndUpdate;
  end;
  RefreshStatus;
end;

procedure TfrmMain.RefreshStatus;
const
  State: array[Boolean] of string = ('saved', 'not saved');
begin
  barStatus.SimpleText := Format('%d customers, %d orders, %s', [FStore.Customers.Count, FStore.Orders.Count,
    State[FStore.Modified]]);
end;

function TfrmMain.SelectedCustomer: TCustomer;
begin
  if lstCustomers.ItemIndex < 0 then
    Result := nil
  else
    Result := TCustomer(lstCustomers.Items.Objects[lstCustomers.ItemIndex]);
end;

function TfrmMain.SelectedOrder: TOrder;
begin
  if Assigned(lvOrders.Selected) then
    Result := TOrder(lvOrders.Selected.Data)
  else
    Result := nil;
end;

procedure TfrmMain.lstCustomersClick(Sender: TObject);
begin
  RefreshOrders;
end;

procedure TfrmMain.lvOrdersDblClick(Sender: TObject);
begin
  btnEditOrderClick(Sender);
end;

procedure TfrmMain.mnuSaveClick(Sender: TObject);
begin
  FStore.Save;
  RefreshStatus;
end;

procedure TfrmMain.tmrAutoSaveTimer(Sender: TObject);
begin
  if not FStore.Modified then
    Exit;
  FStore.Save;
  RefreshStatus;
end;

procedure TfrmMain.mnuExportClick(Sender: TObject);
begin
  if dlgExport.Execute then
    ExportOrdersAsSql(FStore, dlgExport.FileName);
end;

procedure TfrmMain.mnuExitClick(Sender: TObject);
begin
  Close;
end;

procedure TfrmMain.mnuNewCustomerClick(Sender: TObject);
var
  Customer: TCustomer;
begin
  Customer := TCustomer.Create;
  try
    Customer.Id := FStore.NextCustomerId;
    if not TfrmCustomer.Execute(Self, Customer) then
      Exit;
    FStore.Customers.Add(Customer);
    Customer := nil;
    FStore.Changed;
  finally
    Customer.Free;
  end;
end;

procedure TfrmMain.mnuEditCustomerClick(Sender: TObject);
var
  Customer: TCustomer;
begin
  Customer := SelectedCustomer;
  if Assigned(Customer) and TfrmCustomer.Execute(Self, Customer) then
    FStore.Changed;
end;

procedure TfrmMain.mnuDeleteCustomerClick(Sender: TObject);
var
  Customer: TCustomer;
begin
  Customer := SelectedCustomer;
  if not Assigned(Customer) then
    Exit;
  if MessageDlg('Delete ' + Customer.Name + ' and all of his orders?', mtConfirmation, [mbYes, mbNo], 0, mbNo) = mrYes then
    FStore.DeleteCustomer(Customer);
end;

procedure TfrmMain.btnNewOrderClick(Sender: TObject);
var
  Customer: TCustomer;
  Order: TOrder;
begin
  Customer := SelectedCustomer;
  if not Assigned(Customer) then
    Exit;
  Order := TOrder.Create;
  try
    Order.Id := FStore.NextOrderId;
    Order.CustomerId := Customer.Id;
    Order.OrderDate := Date;
    if not TfrmOrder.Execute(Self, Customer, Order) then
      Exit;
    FStore.Orders.Add(Order);
    Order := nil;
    FStore.Changed;
  finally
    Order.Free;
  end;
end;

procedure TfrmMain.btnEditOrderClick(Sender: TObject);
var
  Order: TOrder;
begin
  Order := SelectedOrder;
  if Assigned(Order) and TfrmOrder.Execute(Self, SelectedCustomer, Order) then
    FStore.Changed;
end;

procedure TfrmMain.btnDeleteOrderClick(Sender: TObject);
var
  Order: TOrder;
begin
  Order := SelectedOrder;
  if not Assigned(Order) then
    Exit;
  if MessageDlg(Format('Delete order %d?', [Order.Id]), mtConfirmation, [mbYes, mbNo], 0, mbNo) <> mrYes then
    Exit;
  FStore.Orders.Remove(Order);
  FStore.Changed;
end;

procedure TfrmMain.btnReportClick(Sender: TObject);
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    BuildSalesReport(FStore, FSettings, Lines);
    TfrmReport.Execute(Self, Lines);
  finally
    Lines.Free;
  end;
end;

procedure TfrmMain.btnPrintClick(Sender: TObject);
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    BuildSalesReport(FStore, FSettings, Lines);
    PrintLines(Lines);
  finally
    Lines.Free;
  end;
end;

procedure TfrmMain.mnuSettingsClick(Sender: TObject);
begin
  if not TfrmSettings.Execute(Self, FSettings) then
    Exit;
  FSettings.Save;
  ApplySettings;
end;

procedure TfrmMain.mnuManualClick(Sender: TObject);
begin
  ShowMessage('Pick a customer on the left, then use New order. Double-click an order to change it. ' +
    'Reports / Sales report shows the figures of all customers.');
end;

procedure TfrmMain.mnuAboutClick(Sender: TObject);
begin
  ShowMessage('Order Desk - a small demo program for drag-lint.');
end;

end.
