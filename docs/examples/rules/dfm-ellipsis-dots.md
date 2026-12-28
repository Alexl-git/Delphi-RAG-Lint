---
rule: dfm-ellipsis-dots
scope: project
library: yes
---

# dfm-ellipsis-dots

Two dots look like a full stop too many. Next to Open... and Print... the user sees that somebody did not look at the menu again.

Off by default: 5 findings in 23 sets of real source, all true, are too few to judge the rule.

## Wrong

```dfm
object EditorForm: TEditorForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object FontButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Font..'
    OnClick = FontButtonClick
  end
end
```

## Right

```dfm
object EditorForm: TEditorForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object FontButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Font...'
    OnClick = FontButtonClick
  end
end
```
