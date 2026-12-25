---
rule: sql-unused-variable
units: FireDAC.Comp.Client, FireDAC.Stan.Param, Data.DB
---

# sql-unused-variable

A variable that nothing uses is left over from a change, or the statement that should fill it is missing.

## Wrong

```pascal
procedure ClearLog(AQuery: TFDQuery);
begin
  AQuery.ExecSQL('execute block as ' +
    'declare variable LIMIT_DATE date; ' +
    'begin delete from LOG where ID < 100; end');
end;
```

## Right

```pascal
procedure ClearLog(AQuery: TFDQuery);
begin
  AQuery.ExecSQL('execute block as ' +
    'begin delete from LOG where ID < 100; end');
end;
```
