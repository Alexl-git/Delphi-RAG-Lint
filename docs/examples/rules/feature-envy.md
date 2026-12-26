---
rule: feature-envy
scope: project
---

# feature-envy

The method asks the order for everything and uses nothing of its own. It belongs into the order, where the values are.

## Wrong

```pascal
type
  TOrder = class
  strict private
    FCount, FPrice, FFreight: Integer;
  public
    property Count: Integer read FCount write FCount;
    property Price: Integer read FPrice write FPrice;
    property Freight: Integer read FFreight write FFreight;
  end;

  TInvoice = class
  public
    function TotalOf(AOrder: TOrder): Integer;
  end;

function TInvoice.TotalOf(AOrder: TOrder): Integer;
begin
  Result := AOrder.Count * AOrder.Price + AOrder.Freight;
  if AOrder.Count = 0 then
    Result := AOrder.Freight;
end;
```

## Right

```pascal
type
  TOrder = class
  strict private
    FCount, FPrice, FFreight: Integer;
  public
    function Total: Integer;
    property Count: Integer read FCount write FCount;
    property Price: Integer read FPrice write FPrice;
    property Freight: Integer read FFreight write FFreight;
  end;

  TInvoice = class
  public
    function TotalOf(AOrder: TOrder): Integer;
  end;

function TOrder.Total: Integer;
begin
  Result := FCount * FPrice + FFreight;
end;

function TInvoice.TotalOf(AOrder: TOrder): Integer;
begin
  Result := AOrder.Total;
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
