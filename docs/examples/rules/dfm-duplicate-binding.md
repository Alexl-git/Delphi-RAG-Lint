---
rule: dfm-duplicate-binding
---

# dfm-duplicate-binding

Both fields show the same column. The second was copied and never pointed at the last name, so the user types the last name over the first one.

## Wrong

```dfm
object CustomerForm: TCustomerForm
  object FirstNameEdit: TDBEdit
    DataField = 'FIRST_NAME'
    DataSource = CustomerSource
  end
  object LastNameEdit: TDBEdit
    DataField = 'FIRST_NAME'
    DataSource = CustomerSource
  end
end
```

## Right

```dfm
object CustomerForm: TCustomerForm
  object FirstNameEdit: TDBEdit
    DataField = 'FIRST_NAME'
    DataSource = CustomerSource
  end
  object LastNameEdit: TDBEdit
    DataField = 'LAST_NAME'
    DataSource = CustomerSource
  end
end
```
