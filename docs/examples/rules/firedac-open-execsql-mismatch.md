---
rule: firedac-open-execsql-mismatch
units: FireDAC.Comp.Client
---

# firedac-open-execsql-mismatch

Open expects a result set. An UPDATE returns none, so Open raises at run time although the statement has already been executed.

## Wrong

```pascal
procedure ResetCounters(AQuery: TFDQuery);
begin
  AQuery.SQL.Text := 'UPDATE counters SET hits = 0 WHERE hits > 0';
  AQuery.Open;
end;
```

## Right

```pascal
procedure ResetCounters(AQuery: TFDQuery);
begin
  AQuery.SQL.Text := 'UPDATE counters SET hits = 0 WHERE hits > 0';
  AQuery.ExecSQL;
end;
```
