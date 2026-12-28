---
rule: dfm-skin-differs
scope: project
library: yes
no-compile: needs DevExpress
---

# dfm-skin-differs

The user chooses another skin, and this one button keeps the old one.

## Wrong

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object SkinController: TdxSkinController
    NativeStyle = False
    SkinName = 'WXI'
  end
  object SaveButton: TcxButton
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    Caption = 'Save'
    LookAndFeel.SkinName = 'Office2019Black'
    OnClick = SaveButtonClick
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
  object SkinController: TdxSkinController
    NativeStyle = False
    SkinName = 'WXI'
  end
  object SaveButton: TcxButton
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    Caption = 'Save'
    OnClick = SaveButtonClick
  end
end
```
