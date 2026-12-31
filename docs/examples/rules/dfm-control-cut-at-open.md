---
rule: dfm-control-cut-at-open
scope: project
library: yes
---

# dfm-control-cut-at-open

The form was made narrower after the button was placed. The window opens with 320 pixels inside, and the button ends at 333: its right border is cut off. The user sees it only after making the window wider.

## Wrong

```dfm
object NarrowForm: TNarrowForm
  ClientHeight = 72
  ClientWidth = 320
  object StartImportButton: TButton
    Left = 220
    Top = 32
    Width = 113
    Height = 25
    Caption = 'Start import'
    OnClick = StartImportButtonClick
  end
end
```

## Right

```dfm
object NarrowForm: TNarrowForm
  ClientHeight = 72
  ClientWidth = 320
  object StartImportButton: TButton
    Left = 220
    Top = 32
    Width = 92
    Height = 25
    Caption = 'Start import'
    OnClick = StartImportButtonClick
  end
end
```
