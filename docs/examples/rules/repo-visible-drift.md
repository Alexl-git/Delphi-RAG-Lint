---
rule: repo-visible-drift
scope: project
---

# repo-visible-drift

The repository hides this field from the user. The form shows it, or the other way round.

## Wrong

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersMARGIN: TFloatField
      FieldName = 'MARGIN'
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=MARGIN, FIELD_KIND=1, VISIBLE=0
```

## Right

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersMARGIN: TFloatField
      FieldName = 'MARGIN'
      Visible = False
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=MARGIN, FIELD_KIND=1, VISIBLE=0
```
