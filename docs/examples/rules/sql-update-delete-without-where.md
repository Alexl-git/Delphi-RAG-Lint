---
rule: sql-update-delete-without-where
units: FireDAC.Comp.Client, FireDAC.Stan.Param, Data.DB
---

# sql-update-delete-without-where

Without WHERE the statement changes every row of the table.

## Wrong

```pascal
procedure CloseOrder(AQuery: TFDQuery);
begin
  AQuery.SQL.Text := 'UPDATE ORDERS SET STATUS = 2';
  AQuery.ExecSQL;
end;
```

## Right

```pascal
procedure CloseOrder(AQuery: TFDQuery; AId: Integer);
begin
  AQuery.SQL.Text := 'UPDATE ORDERS SET STATUS = 2 WHERE ID = :ID';
  AQuery.ParamByName('ID').AsInteger := AId;
  AQuery.ExecSQL;
end;
```
