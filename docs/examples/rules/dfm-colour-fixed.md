---
rule: dfm-colour-fixed
scope: project
library: yes
---

# dfm-colour-fixed

The edit stays white when Windows uses a dark or a high-contrast theme, and the text in it, which follows the theme, turns white too.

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
    Color = clWhite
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
    Color = clWindow
    OnChange = NameEditChange
  end
end
```
