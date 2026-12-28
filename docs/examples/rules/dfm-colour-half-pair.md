---
rule: dfm-colour-half-pair
scope: project
library: yes
---

# dfm-colour-half-pair

The edit stays yellow in a dark style, skin or high-contrast theme, but its text turns white: white on yellow cannot be read. Set both colours, or neither.

## Wrong

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    Color = clYellow
    OnChange = NameEditChange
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
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    Color = clYellow
    Font.Color = clBlack
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentFont = False
    OnChange = NameEditChange
  end
end
```
