---
rule: dfm-required-field-without-control
no-proof: the rule does not see fields that stand inside their dataset yet
---

# dfm-required-field-without-control

The field must have a value, but the window has no place to enter one. The user fills in everything he sees and gets "Field TOWN must have a value".

## Wrong

```dfm
object CustomerForm: TCustomerForm
  object Customers: TClientDataSet
    object CustomersName: TStringField
      FieldName = 'NAME'
    end
    object CustomersTown: TStringField
      FieldName = 'TOWN'
      Required = True
    end
  end
  object CustomerSource: TDataSource
    DataSet = Customers
  end
  object NameEdit: TDBEdit
    DataField = 'NAME'
    DataSource = CustomerSource
  end
end
```

## Right

```dfm
object CustomerForm: TCustomerForm
  object Customers: TClientDataSet
    object CustomersName: TStringField
      FieldName = 'NAME'
    end
    object CustomersTown: TStringField
      FieldName = 'TOWN'
      Required = True
    end
  end
  object CustomerSource: TDataSource
    DataSet = Customers
  end
  object NameEdit: TDBEdit
    DataField = 'NAME'
    DataSource = CustomerSource
  end
  object TownEdit: TDBEdit
    DataField = 'TOWN'
    DataSource = CustomerSource
  end
end
```
