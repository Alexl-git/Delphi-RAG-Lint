unit uExport;

/// <summary>Hands the orders over to accounting as an SQL script.</summary>

interface

uses
  uStore;

/// <summary>Writes one INSERT statement per order.</summary>
/// <param name="AStore">Customers and orders.</param>
/// <param name="AFileName">The script file; overwritten.</param>
procedure ExportOrdersAsSql(AStore: TDataStore; const AFileName: string);

implementation

uses
  System.SysUtils,
  System.Classes,
  System.DateUtils,
  uCustomers,
  uOrders,
  uPricing;

function OrderStatement(AOrder: TOrder; ACustomer: TCustomer): string;
var
  Net: Currency;
begin
  Net := AOrder.DiscountedTotal(DiscountFor(ACustomer, AOrder.NetTotal));
  Result := 'INSERT INTO ORDERS (ORDER_ID, CUSTOMER, ORDER_DATE, NET) VALUES (' + IntToStr(AOrder.Id) + ', ''' +
    ACustomer.Name + ''', ''' + Copy(DateToISO8601(AOrder.OrderDate), 1, 10) + ''', ' +
    CurrToStr(Net, TFormatSettings.Invariant) + ');';
end;

procedure ExportOrdersAsSql(AStore: TDataStore; const AFileName: string);
var
  Script: TStringList;
  Customer: TCustomer;
begin
  Script := TStringList.Create;
  for var Order in AStore.Orders do
  begin
    Customer := AStore.FindCustomer(Order.CustomerId);
    if Assigned(Customer) then
      Script.Add(OrderStatement(Order, Customer));
  end;
  Script.SaveToFile(AFileName, TEncoding.UTF8);
  Script.Free;
end;

end.
