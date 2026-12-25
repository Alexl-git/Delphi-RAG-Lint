---
rule: repo-persistent-field-unknown
scope: project
---

# repo-persistent-field-unknown

The form has a field that the table does not have. Opening the query fails with "Field not found".

## Wrong

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersKODE: TStringField
      FieldName = 'KODE'
      Size = 10
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1, CHAR_LENGTH=10
```

## Right

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersCODE: TStringField
      FieldName = 'CODE'
      Size = 10
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1, CHAR_LENGTH=10
```
