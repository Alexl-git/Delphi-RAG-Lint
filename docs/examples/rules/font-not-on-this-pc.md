---
rule: font-not-on-this-pc
scope: project
library: no
---

# font-not-on-this-pc

A colleague chose the font of the company. It is not on this PC, so Windows shows Arial, and the form that is changed and saved here stores widths of Arial.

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
    Font.Name = 'Example Company Sans'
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
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
  end
end
```
