---
rule: enum-read-inside-with
scope: project
also: with-statement
---

# enum-read-inside-with

Inside "with" the name Paid is the property of the order, not the value of the enumeration. The compiler takes the property, and the reader takes the other one.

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

function StateOfNewOrder: TOrderState;
begin
  with NewOrder(Open) do
    Result := Paid;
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

function StateOfNewOrder: TOrderState;
var
  Order: TOrder;
begin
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
