---
rule: dfm-control-overlap
---

# dfm-control-overlap

The label lies over the edit field. In the designer it is hardly visible, but the user cannot click the left part of the field.

## Wrong

```dfm
object NameForm: TNameForm
  object NameEdit: TDBEdit
    Left = 60
    Top = 10
    Width = 200
    Height = 23
    DataField = 'NAME'
    DataSource = NameSource
  end
  object NameLabel: TLabel
    Left = 10
    Top = 12
    Width = 90
    Height = 15
    Caption = 'Name of the customer'
  end
end
```

## Right

```dfm
object NameForm: TNameForm
  object NameEdit: TDBEdit
    Left = 140
    Top = 10
    Width = 200
    Height = 23
    DataField = 'NAME'
    DataSource = NameSource
  end
  object NameLabel: TLabel
    Left = 10
    Top = 12
    Width = 120
    Height = 15
    Caption = 'Name of the customer'
  end
end
```
