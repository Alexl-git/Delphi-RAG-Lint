---
rule: sql-null-comparison
units: System.Classes
---

# sql-null-comparison

A comparison with NULL by = or <> is never true, so the query returns no rows.

## Wrong

```pascal
procedure SelectOpen(ASQL: TStrings);
begin
  ASQL.Text := 'SELECT ID FROM ORDERS WHERE SHIPPED = NULL';
end;
```

## Right

```pascal
procedure SelectOpen(ASQL: TStrings);
begin
  ASQL.Text := 'SELECT ID FROM ORDERS WHERE SHIPPED IS NULL';
end;
```
