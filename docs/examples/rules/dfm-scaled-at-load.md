---
rule: dfm-scaled-at-load
scope: project
library: yes
config: {"target_compiler": "5"}
---

# dfm-scaled-at-load

The font of the form was changed in a text editor, and `TextHeight` was not. In the designer the form looks right. The running program of Delphi 5 multiplies every control by 15/13, the window keeps its size, and the button at the right leaves it.

Off by default: it is only about programs of Delphi 5 and older.

## Wrong

```dfm
object OrderForm: TOrderForm
  Left = 200
  Top = 120
  Width = 408
  Height = 249
  Font.Charset = DEFAULT_CHARSET
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  PixelsPerInch = 96
  TextHeight = 13
  object SaveButton: TButton
    Left = 300
    Top = 170
    Width = 88
    Height = 25
    Caption = 'Save'
    TabOrder = 0
  end
end
```

## Right

```dfm
object OrderForm: TOrderForm
  Left = 200
  Top = 120
  Width = 408
  Height = 249
  Font.Charset = DEFAULT_CHARSET
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Scaled = False
  PixelsPerInch = 96
  TextHeight = 13
  object SaveButton: TButton
    Left = 300
    Top = 170
    Width = 88
    Height = 25
    Caption = 'Save'
    TabOrder = 0
  end
end
```
