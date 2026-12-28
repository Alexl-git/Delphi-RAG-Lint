---
rule: font-not-made-for-size
scope: project
library: no
---

# font-not-made-for-size

Segoe UI Variable has three fonts: Small, Text and Display. Display is drawn for headings: in 10 points its fine strokes turn grey.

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
    Font.Height = -13
    Font.Name = 'Segoe UI Variable Display'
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
    Font.Height = -13
    Font.Name = 'Segoe UI Variable Text'
    ParentFont = False
  end
end
```
