---
rule: repo-caption-drift
scope: project
---

# repo-caption-drift

The same column has one name in the repository and another one in this form. The user takes them for two different things.

## Wrong

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersCODE: TStringField
      FieldName = 'CODE'
      DisplayLabel = 'Number'
      Size = 10
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1, CHAR_LENGTH=10, DISPLAY_LABEL=Order code
```

## Right

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersCODE: TStringField
      FieldName = 'CODE'
      DisplayLabel = 'Order code'
      Size = 10
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1, CHAR_LENGTH=10, DISPLAY_LABEL=Order code
```
