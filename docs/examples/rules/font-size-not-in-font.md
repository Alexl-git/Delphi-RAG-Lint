---
rule: font-size-not-in-font
scope: project
library: no
---

# font-size-not-in-font

MS Sans Serif holds pictures of its letters in 8, 10, 12, 14, 18 and 24 points. For 16 points Windows enlarges smaller ones, and the title of the form has steps like a staircase.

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
    Font.Height = -21
    Font.Name = 'MS Sans Serif'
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
    Font.Height = -21
    Font.Name = 'Tahoma'
    ParentFont = False
  end
end
```
