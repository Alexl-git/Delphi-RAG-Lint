---
rule: repo-key-field-drift
scope: project
---

# repo-key-field-drift

The query finds the row to update by this field. With a field that is not the key, one edit changes several rows.

## Wrong

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    UpdateOptions.KeyFields = 'CUSTOMER_ID'
    object OrdersCUSTOMER_ID: TIntegerField
      FieldName = 'CUSTOMER_ID'
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, PRIMARY_KEY=1
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CUSTOMER_ID, FIELD_KIND=1
DL_DATASETS_INFO: DS_ID=1, UPDATE_TABLE_NAME=ORDERS, KEY_FIELD=ID
```

## Right

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    UpdateOptions.KeyFields = 'ID'
    object OrdersID: TIntegerField
      FieldName = 'ID'
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, PRIMARY_KEY=1
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CUSTOMER_ID, FIELD_KIND=1
DL_DATASETS_INFO: DS_ID=1, UPDATE_TABLE_NAME=ORDERS, KEY_FIELD=ID
```
