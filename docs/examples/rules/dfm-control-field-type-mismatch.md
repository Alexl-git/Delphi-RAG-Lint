---
rule: dfm-control-field-type-mismatch
no-proof: the rule does not see fields that stand inside their dataset yet
---

# dfm-control-field-type-mismatch

The user has to type True or False into the edit field, and "yes" is an error. A check box asks the question the right way.

## Wrong

```dfm
object OrderForm: TOrderForm
  object Orders: TClientDataSet
    object OrdersPaid: TBooleanField
      FieldName = 'PAID'
    end
  end
  object OrderSource: TDataSource
    DataSet = Orders
  end
  object PaidEdit: TDBEdit
    DataField = 'PAID'
    DataSource = OrderSource
  end
end
```

## Right

```dfm
object OrderForm: TOrderForm
  object Orders: TClientDataSet
    object OrdersPaid: TBooleanField
      FieldName = 'PAID'
    end
  end
  object OrderSource: TDataSource
    DataSet = Orders
  end
  object PaidBox: TDBCheckBox
    DataField = 'PAID'
    DataSource = OrderSource
  end
end
```
