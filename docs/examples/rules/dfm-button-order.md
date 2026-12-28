---
rule: dfm-button-order
scope: project
library: yes
---

# dfm-button-order

In the dialogs of Windows OK stands left of Cancel. Who works with the mouse does not read the captions every time, and presses the wrong button here.

Off by default: of 24 findings read in real source 2 were right and worth a change. All 24 put Cancel left of OK, but 22 of them come from related programs that do so nearly everywhere.

## Wrong

```dfm
object RenameDialog: TRenameDialog
  BorderStyle = bsDialog
  ClientHeight = 120
  ClientWidth = 320
  object CancelButton: TButton
    Left = 152
    Top = 80
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
  end
  object OkButton: TButton
    Left = 233
    Top = 80
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
  end
end
```

## Right

```dfm
object RenameDialog: TRenameDialog
  BorderStyle = bsDialog
  ClientHeight = 120
  ClientWidth = 320
  object OkButton: TButton
    Left = 152
    Top = 80
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
  end
  object CancelButton: TButton
    Left = 233
    Top = 80
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
  end
end
```
