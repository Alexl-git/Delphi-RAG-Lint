---
rule: repo-constraint-without-message
scope: project
---

# repo-constraint-without-message

When somebody saves a second order with the same code, the user reads the raw text of the database. With a message in the repository he reads what is wrong.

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
DL_CONSTRAINTS: CONSTRAINT_NAME=UQ_ORDERS_CODE, TABLE_NAME=ORDERS, KIND=UNIQUE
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
DL_CONSTRAINTS: CONSTRAINT_NAME=UQ_ORDERS_CODE, TABLE_NAME=ORDERS, KIND=UNIQUE
DL_ERROR_MESSAGES: CONSTRAINT_NAME=UQ_ORDERS_CODE, CONSTR_TYPE=UNIQUE, MESSAGE_STRING=This order code exists already
```
