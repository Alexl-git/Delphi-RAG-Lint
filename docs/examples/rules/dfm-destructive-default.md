---
rule: dfm-destructive-default
scope: project
library: yes
---

# dfm-destructive-default

People press Enter before they read. Here that deletes the customer.

Off by default: no form in 24 sets of real source has this mistake, so its precision is not measured.

## Wrong

```dfm
object CustomerForm: TCustomerForm
  ClientHeight = 120
  ClientWidth = 320
  object DeleteButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Delete'
    Default = True
    OnClick = DeleteButtonClick
  end
  object KeepButton: TButton
    Left = 89
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Keep'
    OnClick = KeepButtonClick
  end
end
```

## Right

```dfm
object CustomerForm: TCustomerForm
  ClientHeight = 120
  ClientWidth = 320
  object DeleteButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Delete'
    OnClick = DeleteButtonClick
  end
  object KeepButton: TButton
    Left = 89
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Keep'
    Default = True
    OnClick = KeepButtonClick
  end
end
```
