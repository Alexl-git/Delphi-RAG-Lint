---
rule: repo-lookup-dataset-missing
scope: project
---

# repo-lookup-dataset-missing

The repository takes the names from a query that no form has any more. The generated lookup stays empty.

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
      KeyFields = 'CUSTOMER_ID'
      Size = 40
      Lookup = True
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CUSTOMER, FIELD_KIND=3, ISLOOKUP=1, DESTTABLE=CUSTOMER, SOURCEKEY=CUSTOMER_ID, DESTKEY=ID, DESTVALUE=NAME, LOOKUP_DATASET=Clients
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
