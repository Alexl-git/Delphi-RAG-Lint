---
rule: dfm-tabstop-off
scope: project
library: yes
---

# dfm-tabstop-off

The Tab key passes the button by, and it has no Alt key either. Who cannot use a mouse cannot print.

Off by default: 19 findings in 24 sets of real source are too few to judge the rule (19 read, 11 right and worth a change). The others are fields that the program fills, left out of the Tab order on purpose.

## Wrong

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  object PrintButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Print'
    TabStop = False
    OnClick = PrintButtonClick
  end
end
```

## Right

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  object PrintButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Print'
    OnClick = PrintButtonClick
  end
end
```
