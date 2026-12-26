---
rule: enum-read-inside-with
scope: project
units: System.Classes
also: with-statement, with-multiple-items
---

# enum-read-inside-with

Inside "with" the name Paid is the property of the order, not the value of the enumeration. The compiler takes the property, and the reader takes the other one. The index knows the property too when it knows the type of every target; here it does not know TStrings, because no library index is in use.

## Wrong

```pascal
type
  TOrderState = (Open, Paid);

  TOrder = class
  strict private
    FPaid: TOrderState;
  public
    property Paid: TOrderState read FPaid write FPaid;
  end;

function NewOrder(AState: TOrderState): TOrder;
begin
  Result := TOrder.Create;
  Result.Paid := AState;
end;

function StateOfNewOrder(Lines: TStrings): TOrderState;
begin
  with Lines, NewOrder(Open) do
  begin
    Add('new order');
    Result := Paid;
  end;
end;
```

## Right

```pascal
type
  TOrderState = (Open, Paid);

  TOrder = class
  strict private
    FPaid: TOrderState;
  public
    property Paid: TOrderState read FPaid write FPaid;
  end;

function NewOrder(AState: TOrderState): TOrder;
begin
  Result := TOrder.Create;
  Result.Paid := AState;
end;

function StateOfNewOrder(Lines: TStrings): TOrderState;
var
  Order: TOrder;
begin
  Lines.Add('new order');
  Order := NewOrder(TOrderState.Open);
  try
    Order.Paid := TOrderState.Paid;
    Result := Order.Paid;
  finally
    Order.Free;
  end;
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
