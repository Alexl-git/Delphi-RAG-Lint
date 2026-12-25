---
rule: oncalcfields-sets-datafield
no-proof: the rule needs a form file with persistent dataset fields
---

# oncalcfields-sets-datafield

OnCalcFields runs while the dataset is reading. Writing a stored field there raises, or changes data that the user never edited.

## Wrong

```text
procedure TOrderForm.OrdersCalcFields(DataSet: TDataSet);
begin
  OrdersTOTAL.Value := OrdersPRICE.Value * OrdersQTY.Value;   // a column of the table
end;
```

## Right

```text
procedure TOrderForm.OrdersCalcFields(DataSet: TDataSet);
begin
  OrdersLineTotal.Value := OrdersPRICE.Value * OrdersQTY.Value;   // FieldKind = fkCalculated
end;
```
