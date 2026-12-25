---
rule: replace-temp-with-query
scope: project
---

# replace-temp-with-query

A value computed from the fields into a local can only be used in that method. A query method gives it a name that others can use.

## Wrong

```pascal
type
  TOrder = class
  private
    FQuantity: Integer;
    FPrice: Integer;
  public
    constructor Create(AQuantity, APrice: Integer);
    function Due: Integer;
  end;

constructor TOrder.Create(AQuantity, APrice: Integer);
begin
  inherited Create;
  FQuantity := AQuantity;
  FPrice := APrice;
end;

function TOrder.Due: Integer;
var
  Total: Integer;
begin
  Total := FQuantity * FPrice;
  if Total > 100 then
    Result := Total - 5
  else
    Result := Total;
end;
```

## Right

```pascal
type
  TOrder = class
  private
    FQuantity: Integer;
    FPrice: Integer;
    function Total: Integer;
  public
    constructor Create(AQuantity, APrice: Integer);
    function Due: Integer;
  end;

constructor TOrder.Create(AQuantity, APrice: Integer);
begin
  inherited Create;
  FQuantity := AQuantity;
  FPrice := APrice;
end;

function TOrder.Total: Integer;
begin
  Result := FQuantity * FPrice;
end;

function TOrder.Due: Integer;
begin
  if Total > 100 then
    Result := Total - 5
  else
    Result := Total;
end;
```
