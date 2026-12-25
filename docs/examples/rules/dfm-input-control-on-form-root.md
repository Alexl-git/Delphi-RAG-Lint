---
rule: dfm-input-control-on-form-root
no-proof: the rule needs the index of the Delphi library, to know the kind of each component
---

# dfm-input-control-on-form-root

When the window grows, or a second group of fields is added, every control has to be moved by itself. On a panel they move together.

## Wrong

```dfm
object CustomerForm: TCustomerForm
  object NameEdit: TDBEdit
    DataField = 'NAME'
    DataSource = CustomerSource
  end
end
```

## Right

```dfm
object CustomerForm: TCustomerForm
  object InputPanel: TPanel
    Align = alTop
    object NameEdit: TDBEdit
      DataField = 'NAME'
      DataSource = CustomerSource
    end
  end
end
```
