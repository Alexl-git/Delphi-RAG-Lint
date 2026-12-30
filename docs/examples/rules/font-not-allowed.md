---
rule: font-not-allowed
config: {"allowed_fonts": ["Inter Variable Text"]}
---

# font-not-allowed

The program was moved to one font. This form came over from the old version later and still has the old one, so it looks like part of another program.

The list is the setting `allowed_fonts` in drag-lint-lint.json: a name or a list of names, a `*` at the end is any rest. Without the list the rule reports nothing.

Off by default: only you know the list. With a usual list for each of six sets of real source, 34 findings were read and 31 were right. The others were a font of signs, which belongs on the list, and a font the user can choose.

## Wrong

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Font.Height = -12
  Font.Name = 'Inter Variable Text'
  object TotalLabel: TLabel
    Caption = 'Total'
    Font.Height = -16
    Font.Name = 'Tahoma'
    ParentFont = False
  end
end
```

## Right

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Font.Height = -12
  Font.Name = 'Inter Variable Text'
  object TotalLabel: TLabel
    Caption = 'Total'
    Font.Height = -16
    Font.Name = 'Inter Variable Text'
    ParentFont = False
  end
end
```
