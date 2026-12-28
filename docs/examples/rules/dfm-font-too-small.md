---
rule: dfm-font-too-small
scope: project
library: yes
---

# dfm-font-too-small

Six points can be read on the screen of the programmer, but not by everybody who has to read the terms.

Off by default: 16 findings in 24 sets of real source are too few to judge the rule (13 read, 10 right and worth a change).

## Wrong

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  object TermsLabel: TLabel
    Left = 8
    Top = 8
    Width = 200
    Height = 11
    Caption = 'Prices without tax'
    Font.Height = -8
    Font.Name = 'Tahoma'
    ParentFont = False
  end
end
```

## Right

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  object TermsLabel: TLabel
    Left = 8
    Top = 8
    Width = 200
    Height = 13
    Caption = 'Prices without tax'
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
  end
end
```
