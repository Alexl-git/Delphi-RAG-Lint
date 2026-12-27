---
rule: dfm-text-low-contrast
scope: project
library: yes
---

# dfm-text-low-contrast

Yellow on light grey is there, but nobody reads it.

## Wrong

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Color = clBtnFace
  Font.Height = -11
  Font.Name = 'Tahoma'
  object OverdueLabel: TLabel
    Left = 8
    Top = 8
    Width = 80
    Height = 13
    Caption = 'Overdue'
    Font.Color = clYellow
    Font.Height = -11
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
  Color = clBtnFace
  Font.Height = -11
  Font.Name = 'Tahoma'
  object OverdueLabel: TLabel
    Left = 8
    Top = 8
    Width = 80
    Height = 13
    Caption = 'Overdue'
    Font.Color = clMaroon
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
  end
end
```
