---
rule: font-too-small-to-read
scope: project
library: no
---

# font-too-small-to-read

Calibri looks right in 8 points in the designer of a large screen. On a usual one its small letters are 5 pixels high, as those of Tahoma in 7 points, and the user bends forward.

## Wrong

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  PixelsPerInch = 96
  object NameLabel: TLabel
    Left = 8
    Top = 8
    Width = 90
    Height = 16
    Caption = 'Customer'
    Font.Height = -11
    Font.Name = 'Calibri'
    ParentFont = False
  end
end
```

## Right

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  PixelsPerInch = 96
  object NameLabel: TLabel
    Left = 8
    Top = 8
    Width = 90
    Height = 16
    Caption = 'Customer'
    Font.Height = -12
    Font.Name = 'Calibri'
    ParentFont = False
  end
end
```
