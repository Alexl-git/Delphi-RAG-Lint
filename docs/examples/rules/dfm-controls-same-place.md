---
rule: dfm-controls-same-place
scope: project
library: yes
---

# dfm-controls-same-place

The second edit field lies over the first one, and no code shows them in turn. The user never sees the first one, but the Tab key still stops there.

## Wrong

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 420
  Font.Height = -11
  Font.Name = 'Tahoma'
  object StreetEdit: TEdit
    Left = 8
    Top = 8
    Width = 200
    Height = 21
    TabOrder = 0
    OnChange = StreetEditChange
  end
  object TownEdit: TEdit
    Left = 8
    Top = 8
    Width = 200
    Height = 21
    TabOrder = 1
    OnChange = TownEditChange
  end
end
```

## Right

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 420
  Font.Height = -11
  Font.Name = 'Tahoma'
  object StreetEdit: TEdit
    Left = 8
    Top = 8
    Width = 200
    Height = 21
    TabOrder = 0
    OnChange = StreetEditChange
  end
  object TownEdit: TEdit
    Left = 8
    Top = 40
    Width = 200
    Height = 21
    TabOrder = 1
    OnChange = TownEditChange
  end
end
```
