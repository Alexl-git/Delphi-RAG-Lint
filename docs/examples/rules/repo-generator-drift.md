---
rule: repo-generator-drift
scope: project
---

# repo-generator-drift

Two generators give out keys for one table. Sooner or later both give the same number, and the insert fails.

## Wrong

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    UpdateOptions.GeneratorName = 'GEN_ORDER'
    object OrdersID: TIntegerField
      FieldName = 'ID'
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, PRIMARY_KEY=1
DL_DATASETS_INFO: DS_ID=1, UPDATE_TABLE_NAME=ORDERS, KEY_FIELD=ID, NAME_GENERATOR=GEN_ORDERS_ID
```

## Right

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    UpdateOptions.GeneratorName = 'GEN_ORDERS_ID'
    object OrdersID: TIntegerField
      FieldName = 'ID'
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, PRIMARY_KEY=1
DL_DATASETS_INFO: DS_ID=1, UPDATE_TABLE_NAME=ORDERS, KEY_FIELD=ID, NAME_GENERATOR=GEN_ORDERS_ID
```
