---
rule: disallowed-dfm-property
config: {"disallowed": {"dfm_properties": [{"name": "*.ParentFont=False", "reason": "all text follows the font of the form"}]}}
---

# disallowed-dfm-property

The team agreed that all text follows the font of the form, so that one change reaches every label. This label has its own setting: after the next change of the font it is the one that looks old. A list of forbidden properties in the lint configuration finds it before anybody sees it.

## Wrong

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  object TotalLabel: TLabel
    Caption = 'Total'
    ParentFont = False
  end
end
```

## Right

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  object TotalLabel: TLabel
    Caption = 'Total'
  end
end
```
