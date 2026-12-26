---
rule: param-type-mismatch
no-proof: the rule needs the column type from the field repository, and it stayed silent on the trial pairs (a cut-off value, a date set as text)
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
