---
rule: param-type-mismatch
no-proof: the rule needs the database schema to know the column type
---

# param-type-mismatch

The parameter is set with an accessor of another type than the column. The value is converted, cut off or rejected by the database.

## Wrong

```text
  Query.SQL.Text := 'UPDATE ORDERS SET TOTAL = :TOTAL';   // TOTAL NUMERIC(12,2)
  Query.ParamByName('TOTAL').AsInteger := Trunc(Total);
```

## Right

```text
  Query.SQL.Text := 'UPDATE ORDERS SET TOTAL = :TOTAL';
  Query.ParamByName('TOTAL').AsCurrency := Total;
```
