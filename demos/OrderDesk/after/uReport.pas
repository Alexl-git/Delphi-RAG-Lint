unit uReport;

/// <summary>The sales report: one section per customer and a total.</summary>

interface

uses
  System.Classes,
  uStore,
  uSettings;

/// <summary>Writes the sales report into a list of lines.</summary>
/// <param name="AStore">Customers and orders.</param>
/// <param name="ASettings">Company name and tax rate.</param>
/// <param name="ALines">Receives the report; cleared first.</param>
procedure BuildSalesReport(AStore: TDataStore; ASettings: TSettings; ALines: TStrings);

implementation

uses
  System.SysUtils,
  uModelTypes,
  uCustomers,
  uOrders;

const
  DateLayout = 'yyyy-mm-dd';

function WithVat(ANet: Currency; AVatPercent: Double): Currency;
const
  Whole = 100;
begin
  Result := ANet + ANet * AVatPercent / Whole;
end;

function IsOverdue(AOrder: TOrder): Boolean;
const
  DaysToPay = 30;
begin
  Result := not AOrder.Paid and (Date - AOrder.OrderDate > DaysToPay);
end;

function OrderLine(AOrder: TOrder; ACustomer: TCustomer): string;
const
  State: array[Boolean] of string = ('open', 'paid');
begin
  Result := Format('  Order %d of %s  %10s  %s', [AOrder.Id, FormatDateTime(DateLayout, AOrder.OrderDate),
    MoneyText(AOrder.DiscountedTotal(ACustomer.Grade)), State[AOrder.Paid]]);
  if IsOverdue(AOrder) then
    Result := Result + '  overdue';
end;

function CustomerSection(AStore: TDataStore; ACustomer: TCustomer; ALines: TStrings): Currency;
var
  OpenNumbers: TStringList;
begin
  Result := 0;
  OpenNumbers := TStringList.Create;
  try
  ALines.Add('');
  ALines.Add(ACustomer.DisplayName + '  (credit limit: ' + ACustomer.CreditText + ')');
    for var Order in AStore.Orders do
      if Order.CustomerId = ACustomer.Id then
      begin
        ALines.Add(OrderLine(Order, ACustomer));
        Result := Result + Order.DiscountedTotal(ACustomer.Grade);
        if not Order.Paid then
          OpenNumbers.Add(IntToStr(Order.Id));
      end;
    if OpenNumbers.Count > 0 then
      ALines.Add('  open orders: ' + OpenNumbers.CommaText);
  finally
    OpenNumbers.Free;
  end;
end;

procedure BuildSalesReport(AStore: TDataStore; ASettings: TSettings; ALines: TStrings);
var
  Total: Currency;
begin
  ALines.Clear;
  ALines.Add(ASettings.CompanyName + ' - sales report');
  Total := 0;
  for var Customer in AStore.Customers do
    Total := Total + CustomerSection(AStore, Customer, ALines);
  ALines.Add('');
  ALines.Add('Total without tax: ' + MoneyText(Total));
  ALines.Add('Total with tax:    ' + MoneyText(WithVat(Total, ASettings.VatPercent)));
end;

end.
