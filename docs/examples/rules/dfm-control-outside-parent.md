---
rule: dfm-control-outside-parent
scope: project
library: yes
---

# dfm-control-outside-parent

The panel was made lower after the button was placed. Windows draws a control only inside its parent, and a panel with alTop does not become higher with the window, so the lower part of the button is never seen.

## Wrong

```dfm
object OrderForm: TOrderForm
  ClientHeight = 200
  ClientWidth = 320
  object TopPanel: TPanel
    Left = 0
    Top = 0
    Width = 320
    Height = 30
    Align = alTop
    object SaveButton: TButton
      Left = 8
      Top = 16
      Width = 75
      Height = 25
      Caption = 'Save'
      OnClick = SaveButtonClick
    end
  end
end
```

## Right

```dfm
object OrderForm: TOrderForm
  ClientHeight = 200
  ClientWidth = 320
  object TopPanel: TPanel
    Left = 0
    Top = 0
    Width = 320
    Height = 49
    Align = alTop
    object SaveButton: TButton
      Left = 8
      Top = 16
      Width = 75
      Height = 25
      Caption = 'Save'
      OnClick = SaveButtonClick
    end
  end
end
```
