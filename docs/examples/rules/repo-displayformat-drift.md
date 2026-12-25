---
rule: repo-displayformat-drift
scope: project
---

# repo-displayformat-drift

The repository says how an amount looks. This form shows one decimal place less, and the sum on the screen does not agree with the one on paper.

## Wrong

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersTOTAL: TFloatField
      FieldName = 'TOTAL'
      DisplayFormat = '0.0'
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=TOTAL, FIELD_KIND=1, DISPLAY_FORMAT=0.00
```

## Right

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersTOTAL: TFloatField
      FieldName = 'TOTAL'
      DisplayFormat = '0.00'
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=TOTAL, FIELD_KIND=1, DISPLAY_FORMAT=0.00
```
