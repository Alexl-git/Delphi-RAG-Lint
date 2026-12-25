---
rule: repo-lookup-keyfields-drift
scope: project
---

# repo-lookup-keyfields-drift

The lookup starts from the wrong column. The form shows a customer name, but the name of another customer.

## Wrong

```dfm
object OrderModule: TOrderModule
  object Customers: TFDQuery
    UpdateOptions.UpdateTableName = 'CUSTOMER'
  end
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersCUSTOMER: TStringField
      FieldKind = fkLookup
      FieldName = 'CUSTOMER'
      LookupDataSet = Customers
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'AGENT_ID'
      Size = 40
      Lookup = True
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CUSTOMER, FIELD_KIND=3, ISLOOKUP=1, DESTTABLE=CUSTOMER, SOURCEKEY=CUSTOMER_ID, DESTKEY=ID, DESTVALUE=NAME, LOOKUP_DATASET=Customers
```

## Right

```dfm
object OrderModule: TOrderModule
  object Customers: TFDQuery
    UpdateOptions.UpdateTableName = 'CUSTOMER'
  end
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersCUSTOMER: TStringField
      FieldKind = fkLookup
      FieldName = 'CUSTOMER'
      LookupDataSet = Customers
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'CUSTOMER_ID'
      Size = 40
      Lookup = True
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CUSTOMER, FIELD_KIND=3, ISLOOKUP=1, DESTTABLE=CUSTOMER, SOURCEKEY=CUSTOMER_ID, DESTKEY=ID, DESTVALUE=NAME, LOOKUP_DATASET=Customers
```
