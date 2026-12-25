---
rule: nullable-read-as-value
no-proof: the rule needs the database schema to know that the column is nullable
---

# nullable-read-as-value

A NULL in the column is read as 0. A missing value and a real zero can no longer be told apart.

## Wrong

```text
  Discount := Query.FieldByName('DISCOUNT').AsFloat;
```

## Right

```text
  if Query.FieldByName('DISCOUNT').IsNull then
    Discount := DefaultDiscount
  else
    Discount := Query.FieldByName('DISCOUNT').AsFloat;
```
