---
rule: dfm-dialog-no-default
scope: project
library: yes
---

# dfm-dialog-no-default

The user types a name and presses Enter. The dialog stays open, and he has to take the mouse or the Tab key to reach OK.

On by default. In 25 sets of real source 30 findings; 29 were read, 26 of them were right and worth a change.

## Wrong

```dfm
object RenameDialog: TRenameDialog
  BorderStyle = bsDialog
  ClientHeight = 120
  ClientWidth = 320
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 300
    Height = 21
    TextHint = 'New name'
  end
  object OkButton: TButton
    Left = 152
    Top = 80
    Width = 75
    Height = 25
    Caption = 'OK'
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

## Right

```dfm
object RenameDialog: TRenameDialog
  BorderStyle = bsDialog
  ClientHeight = 120
  ClientWidth = 320
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 300
    Height = 21
    TextHint = 'New name'
  end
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
