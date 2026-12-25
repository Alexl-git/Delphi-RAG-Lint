---
rule: repo-size-drift
scope: project
also: schema-length-bound
---

# repo-size-drift

The column holds 40 characters, the form still says 20. Opening the query can fail with a size mismatch, or the user cannot enter a text that the column would hold.

## Wrong

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersNOTE: TStringField
      FieldName = 'NOTE'
      Size = 20
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=NOTE, FIELD_KIND=1, CHAR_LENGTH=40
```

## Right

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersNOTE: TStringField
      FieldName = 'NOTE'
      Size = 40
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=NOTE, FIELD_KIND=1, CHAR_LENGTH=40
```
