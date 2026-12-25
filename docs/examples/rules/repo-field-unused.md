---
rule: repo-field-unused
scope: project
---

# repo-field-unused

The repository describes a field that no form, no lookup and no code uses. Take it out, or find the form that lost it.

## Wrong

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
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=OLD_CODE, FIELD_KIND=1, CHAR_LENGTH=10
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
