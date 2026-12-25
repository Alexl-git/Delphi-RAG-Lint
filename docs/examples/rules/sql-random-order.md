---
rule: sql-random-order
units: FireDAC.Comp.Client, FireDAC.Stan.Param
---

# sql-random-order

Sorting by a random value reads and sorts the whole table to return one row.

## Wrong

```pascal
procedure PickOne(AQuery: TFDQuery);
begin
  AQuery.SQL.Text := 'SELECT FIRST 1 ID FROM PART ORDER BY RAND()';
  AQuery.Open;
end;
```

## Right

```pascal
procedure PickOne(AQuery: TFDQuery; ARow: Integer);
begin
  AQuery.SQL.Text := 'SELECT FIRST 1 SKIP :SKIPPED ID FROM PART ORDER BY ID';
  AQuery.ParamByName('SKIPPED').AsInteger := ARow;
  AQuery.Open;
end;
```
