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
  uOrders;

function OrderStatement(AOrder: TOrder; ACustomer: TCustomer): string;
const
  Head = 'INSERT INTO ORDERS (ORDER_ID, CUSTOMER, ORDER_DATE, NET) VALUES (';
var
  Values: TArray<string>;
begin
  Values := [IntToStr(AOrder.Id), QuotedStr(ACustomer.Name), QuotedStr(Copy(DateToISO8601(AOrder.OrderDate), 1, 10)),
    CurrToStr(AOrder.DiscountedTotal(ACustomer.Grade), TFormatSettings.Invariant)];
  Result := Head + string.Join(', ', Values) + ');';
end;

procedure ExportOrdersAsSql(AStore: TDataStore; const AFileName: string);
var
  Script: TStringList;
  Customer: TCustomer;
begin
  Script := TStringList.Create;
  try
    for var Order in AStore.Orders do
    begin
      Customer := AStore.FindCustomer(Order.CustomerId);
      if Assigned(Customer) then
        Script.Add(OrderStatement(Order, Customer));
    end;
    Script.SaveToFile(AFileName, TEncoding.UTF8);
  finally
    Script.Free;
  end;
end;

end.
