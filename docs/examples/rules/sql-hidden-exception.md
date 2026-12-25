---
rule: sql-hidden-exception
units: FireDAC.Comp.Client, FireDAC.Stan.Param, Data.DB
---

# sql-hidden-exception

"when any do" with an empty body swallows every error: the block ends as if it had worked and the data is incomplete.

## Wrong

```pascal
procedure AddStock(AQuery: TFDQuery);
begin
  AQuery.ExecSQL('execute block as begin ' +
    'update PART set STOCK = STOCK + 1; ' +
    'when any do begin end end');
end;
```

## Right

```pascal
procedure AddStock(AQuery: TFDQuery);
begin
  AQuery.ExecSQL('execute block as begin ' +
    'update PART set STOCK = STOCK + 1; ' +
    'when any do begin insert into ERROR_LOG (MESSAGE) values (''stock''); exception; end end');
end;
```
