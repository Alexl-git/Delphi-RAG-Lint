---
rule: dfm-radio-none-selected
scope: project
library: yes
---

# dfm-radio-none-selected

The group opens with nothing chosen. The user goes on without noticing it, and the program works with `ItemIndex = -1`.

Off by default: 15 findings in 24 sets of real source are too few to judge the rule (4 read, 3 right and worth a change).

## Wrong

```dfm
object PrintForm: TPrintForm
  ClientHeight = 120
  ClientWidth = 320
  object PaperGroup: TRadioGroup
    Left = 8
    Top = 8
    Width = 150
    Height = 80
    Caption = 'Paper'
    Items.Strings = (
      'Portrait'
      'Landscape')
    OnClick = PaperGroupClick
  end
end
```

## Right

```dfm
object PrintForm: TPrintForm
  ClientHeight = 120
  ClientWidth = 320
  object PaperGroup: TRadioGroup
    Left = 8
    Top = 8
    Width = 150
    Height = 80
    Caption = 'Paper'
    ItemIndex = 0
    Items.Strings = (
      'Portrait'
      'Landscape')
    OnClick = PaperGroupClick
  end
end
```
