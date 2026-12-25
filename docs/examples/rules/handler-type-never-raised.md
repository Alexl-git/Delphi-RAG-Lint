---
rule: handler-type-never-raised
units: System.SysUtils
scope: project
---

# handler-type-never-raised

The handler names an exception that no code raises. The special treatment never happens, and the real failure takes another path.

## Wrong

```pascal
type
  EStockEmpty = class(Exception);

procedure TakeItem(var AStock: Integer);
begin
  if AStock = 0 then
    raise EAbort.Create('No stock');
  Dec(AStock);
end;

procedure Order(var AStock: Integer);
begin
  try
    TakeItem(AStock);
  except
    on EStockEmpty do
      AStock := 10;
  end;
end;
```

## Right

```pascal
type
  EStockEmpty = class(Exception);

procedure TakeItem(var AStock: Integer);
begin
  if AStock = 0 then
    raise EStockEmpty.Create('No stock');
  Dec(AStock);
end;

procedure Order(var AStock: Integer);
begin
  try
    TakeItem(AStock);
  except
    on EStockEmpty do
      AStock := 10;
  end;
end;
```
