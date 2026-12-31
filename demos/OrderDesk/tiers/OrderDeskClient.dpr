program OrderDeskClient;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  Data.FmtBcd,
  IuMicObject in 'shared\IuMicObject.PAS',
  uMicStreamTypes in 'shared\uMicStreamTypes.PAS',
  uMicBinaryStream in 'shared\uMicBinaryStream.PAS',
  uMicObjectBase in 'shared\uMicObjectBase.PAS',
  iCUSTOMER in 'shared\iCUSTOMER.PAS',
  uCUSTOMER in 'shared\uCUSTOMER.PAS',
  iORDERS in 'shared\iORDERS.PAS',
  uORDERS in 'shared\uORDERS.PAS',
  iORDER_ITEM in 'shared\iORDER_ITEM.PAS',
  uORDER_ITEM in 'shared\uORDER_ITEM.PAS',
  uOrderDeskProtocol in 'uOrderDeskProtocol.pas',
  uRowClient in 'uRowClient.pas';

const
  CUSTOMER_KEY = 1;
  MISSING_KEY = 99;
  ORDER_KEY = 10;

procedure SaveItem(pClient: TRowClient; pNumber: Integer; const pProduct: string; pQuantity: Integer; const pPrice: string);
var
  Item: ImcORDER_ITEM;
begin
  Item:= TmcORDER_ITEM.Create(nil);
  Item.ORDER_ID:= ORDER_KEY;
  Item.ITEM_NO:= pNumber;
  Item.PRODUCT:= pProduct;
  Item.QUANTITY:= pQuantity;
  Item.PRICE:= StrToBcd(pPrice, TFormatSettings.Invariant);
  pClient.Save('ORDER_ITEM', Item);
end;

procedure SaveOrder(pClient: TRowClient);
var
  Customer: ImcCUSTOMER;
  Order: ImcORDERS;
begin
  Customer:= TmcCUSTOMER.Create(nil);
  Customer.CUSTOMER_ID:= CUSTOMER_KEY;
  Customer.NAME:= 'Baker';
  Customer.CITY:= 'Bristol';
  Customer.CREDIT_LIMIT:= StrToBcd('2500.50', TFormatSettings.Invariant);
  pClient.Save('CUSTOMER', Customer);

  Order:= TmcORDERS.Create(nil);
  Order.ORDER_ID:= ORDER_KEY;
  Order.CUSTOMER_ID:= CUSTOMER_KEY;
  Order.ORDER_DATE:= Date;
  pClient.Save('ORDERS', Order);

  SaveItem(pClient, 1, 'Flour, 25 kg', 4, '18.50');
  SaveItem(pClient, 2, 'Yeast, 1 kg', 2, '6.95');
  Writeln('saved: a customer and an order with two items');
end;

procedure ShowCustomer(pClient: TRowClient; pKey: Integer);
var
  Customer: ImcCUSTOMER;
begin
  Customer:= TmcCUSTOMER.Create(nil);
  Customer.CUSTOMER_ID:= pKey;
  if pClient.Load('CUSTOMER', Customer) then
    Writeln(Format('customer %d: %s, %s, credit limit %s', [pKey, Customer.NAME, Customer.CITY,
      BcdToStr(Customer.CREDIT_LIMIT, TFormatSettings.Invariant)]))
  else
    Writeln(Format('customer %d: not found', [pKey]));
end;

procedure ShowOrder(pClient: TRowClient);
var
  Order: ImcORDERS;
  Item: ImcORDER_ITEM;
  Number: Integer;
begin
  Order:= TmcORDERS.Create(nil);
  Order.ORDER_ID:= ORDER_KEY;
  if not pClient.Load('ORDERS', Order) then
    Exit;
  Writeln(Format('order %d of customer %d, %s', [ORDER_KEY, Order.CUSTOMER_ID, FormatDateTime('yyyy-mm-dd', Order.ORDER_DATE)]));
  { there is no generated list of the items: ask for number 1, 2, ... until one is missing }
  Number:= 1;
  Item:= TmcORDER_ITEM.Create(nil);
  Item.ORDER_ID:= ORDER_KEY;
  Item.ITEM_NO:= Number;
  while pClient.Load('ORDER_ITEM', Item) do
  begin
    Writeln(Format('  %d  %s: %d x %s', [Number, Item.PRODUCT, Item.QUANTITY, BcdToStr(Item.PRICE, TFormatSettings.Invariant)]));
    Inc(Number);
    Item.ITEM_NO:= Number;
  end;
end;

{ two users want the same customer: the first gets it, the second reads who has it }
procedure ShowLock(pClient: TRowClient);
var
  Second: TRowClient;
  Mine: ImcCUSTOMER;
  Other: ImcCUSTOMER;
  Lock: string;
  NoLock: string;
begin
  Mine:= TmcCUSTOMER.Create(nil);
  Mine.CUSTOMER_ID:= CUSTOMER_KEY;
  if not pClient.Edit('CUSTOMER', Mine, Lock) then
    Exit;
  Second:= TRowClient.Create('Ben');
  try
    Other:= TmcCUSTOMER.Create(nil);
    Other.CUSTOMER_ID:= CUSTOMER_KEY;
    try
      Second.Edit('CUSTOMER', Other, NoLock);
    except
      on E: ERowLocked do
        Writeln('Ben cannot edit the customer: ', E.Message);
    end;
  finally
    Second.Free;
  end;
  Mine.CITY:= 'Bath';
  pClient.SaveAndExit('CUSTOMER', Mine, Lock);
  Writeln('Ann saved the customer and left it');
end;

procedure Run;
var
  Client: TRowClient;
begin
  Client:= TRowClient.Create('Ann');
  try
    SaveOrder(Client);
    ShowCustomer(Client, CUSTOMER_KEY);
    ShowLock(Client);
    ShowOrder(Client);
    ShowCustomer(Client, MISSING_KEY);
  finally
    Client.Free;
  end;
end;

begin
  try
    Run;
  except
    on E: Exception do
    begin
      Writeln(E.ClassName, ': ', E.Message);
      ExitCode:= 1;
    end;
  end;
end.
