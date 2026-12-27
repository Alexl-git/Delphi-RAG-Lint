---
rule: dfm-colour-pair-mixed
scope: project
library: yes
---

# dfm-colour-pair-mixed

Windows promises contrast only inside a pair. In another theme the normal text colour on the selection colour can be hard to read.

## Wrong

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object SelectedPanel: TPanel
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    Caption = 'Selected'
    Color = clHighlight
    ParentBackground = False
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
  object SelectedPanel: TPanel
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    Caption = 'Selected'
    Color = clHighlight
    Font.Color = clHighlightText
    Font.Height = -11
    Font.Name = 'Tahoma'
    ParentBackground = False
    ParentFont = False
  end
end
```
