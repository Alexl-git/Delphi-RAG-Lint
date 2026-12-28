---
rule: dfm-access-key-missing
scope: project
library: yes
---

# dfm-access-key-missing

Four buttons answer to Alt and a letter. The fifth was added later, and who works without the mouse cannot reach it as fast.

On by default. In 25 sets of real source 35 findings; 35 were read, 33 of them were right and worth a change.

## Wrong

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  object AddButton: TButton
    Left = 8
    Top = 8
    Width = 70
    Height = 25
    Caption = '&Add'
    OnClick = AddButtonClick
  end
  object EditButton: TButton
    Left = 84
    Top = 8
    Width = 70
    Height = 25
    Caption = '&Edit'
    OnClick = EditButtonClick
  end
  object FindButton: TButton
    Left = 160
    Top = 8
    Width = 70
    Height = 25
    Caption = '&Find'
    OnClick = FindButtonClick
  end
  object NextButton: TButton
    Left = 236
    Top = 8
    Width = 70
    Height = 25
    Caption = '&Next'
    OnClick = NextButtonClick
  end
  object PrintButton: TButton
    Left = 8
    Top = 40
    Width = 70
    Height = 25
    Caption = 'Print'
    OnClick = PrintButtonClick
  end
end
```

## Right

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  object AddButton: TButton
    Left = 8
    Top = 8
    Width = 70
    Height = 25
    Caption = '&Add'
    OnClick = AddButtonClick
  end
  object EditButton: TButton
    Left = 84
    Top = 8
    Width = 70
    Height = 25
    Caption = '&Edit'
    OnClick = EditButtonClick
  end
  object FindButton: TButton
    Left = 160
    Top = 8
    Width = 70
    Height = 25
    Caption = '&Find'
    OnClick = FindButtonClick
  end
  object NextButton: TButton
    Left = 236
    Top = 8
    Width = 70
    Height = 25
    Caption = '&Next'
    OnClick = NextButtonClick
  end
  object PrintButton: TButton
    Left = 8
    Top = 40
    Width = 70
    Height = 25
    Caption = '&Print'
    OnClick = PrintButtonClick
  end
end
```
