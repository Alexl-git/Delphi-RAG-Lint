---
rule: repo-handler-orphan
scope: project
---

# repo-handler-orphan

The repository has the text of an event handler for this field, but the form does not call it. The field shows its raw value, and nobody sees why.

## Wrong

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersSTATE: TStringField
      FieldName = 'STATE'
      Size = 10
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=STATE, FIELD_KIND=1, CHAR_LENGTH=10, ONGETTEXT_BODY=ShowState;
```

## Right

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersSTATE: TStringField
      FieldName = 'STATE'
      Size = 10
      OnGetText = OrdersSTATEGetText
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=STATE, FIELD_KIND=1, CHAR_LENGTH=10, ONGETTEXT_BODY=ShowState;
```
