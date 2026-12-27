---
rule: dfm-label-overlap
scope: project
library: yes
---

# dfm-label-overlap

The label has grown with its text and runs under the edit field. The user reads "Name of" and guesses the rest.

## Wrong

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 420
  Font.Height = -11
  Font.Name = 'Tahoma'
  object NameLabel: TLabel
    Left = 8
    Top = 11
    Width = 105
    Height = 13
    Caption = 'Name of the customer'
  end
  object NameEdit: TEdit
    Left = 60
    Top = 8
    Width = 200
    Height = 21
    TabOrder = 0
    OnChange = NameEditChange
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
  object NameLabel: TLabel
    Left = 8
    Top = 11
    Width = 105
    Height = 13
    Caption = 'Name of the customer'
  end
  object NameEdit: TEdit
    Left = 124
    Top = 8
    Width = 200
    Height = 21
    TabOrder = 0
    OnChange = NameEditChange
  end
end
```
