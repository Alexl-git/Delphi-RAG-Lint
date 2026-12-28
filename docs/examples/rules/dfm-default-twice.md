---
rule: dfm-default-twice
scope: project
library: yes
---

# dfm-default-twice

Enter presses only one of the two buttons, whichever the form asks first. Which one that is changes when somebody changes the order of the controls.

Off by default: 8 findings in 24 sets of real source are too few to judge the rule (8 read, 8 right and worth a change).

## Wrong

```dfm
object SearchForm: TSearchForm
  ClientHeight = 120
  ClientWidth = 320
  object SearchButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Search'
    Default = True
    OnClick = SearchButtonClick
  end
  object PrintButton: TButton
    Left = 89
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Print'
    Default = True
    OnClick = PrintButtonClick
  end
end
```

## Right

```dfm
object SearchForm: TSearchForm
  ClientHeight = 120
  ClientWidth = 320
  object SearchButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Search'
    Default = True
    OnClick = SearchButtonClick
  end
  object PrintButton: TButton
    Left = 89
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Print'
    OnClick = PrintButtonClick
  end
end
```
