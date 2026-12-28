---
rule: dfm-input-no-label
scope: project
library: yes
---

# dfm-input-no-label

The second field stands alone. Only the programmer knows that it is for the city.

Off by default: of 30 findings read in real source 16 were right and worth a change. The others are search and filter fields, or fields that the text of a neighbour explains.

## Wrong

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  object NameLabel: TLabel
    Left = 8
    Top = 11
    Width = 40
    Height = 13
    Caption = 'Name'
  end
  object NameEdit: TEdit
    Left = 60
    Top = 8
    Width = 150
    Height = 21
  end
  object CityEdit: TEdit
    Left = 60
    Top = 60
    Width = 150
    Height = 21
  end
end
```

## Right

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  object NameLabel: TLabel
    Left = 8
    Top = 11
    Width = 40
    Height = 13
    Caption = 'Name'
  end
  object NameEdit: TEdit
    Left = 60
    Top = 8
    Width = 150
    Height = 21
  end
  object CityLabel: TLabel
    Left = 8
    Top = 63
    Width = 40
    Height = 13
    Caption = 'City'
  end
  object CityEdit: TEdit
    Left = 60
    Top = 60
    Width = 150
    Height = 21
  end
end
```
