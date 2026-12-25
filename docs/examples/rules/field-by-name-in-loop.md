---
rule: field-by-name-in-loop
units: Data.DB
---

# field-by-name-in-loop

FieldByName compares the name with all columns, again for every row. With a wide table that takes longer than reading the data.

## Wrong

```pascal
function SumOfAmounts(AOrders: TDataSet): Integer;
begin
  Result := 0;
  while not AOrders.Eof do
  begin
    Result := Result + AOrders.FieldByName('AMOUNT').AsInteger;
    AOrders.Next;
  end;
end;
```

## Right

```pascal
function SumOfAmounts(AOrders: TDataSet): Integer;
var
  Amount: TField;
begin
  Result := 0;
  Amount := AOrders.FieldByName('AMOUNT');
  while not AOrders.Eof do
  begin
    Result := Result + Amount.AsInteger;
    AOrders.Next;
  end;
end;
```
