---
rule: dfm-button-heights
scope: project
library: yes
---

# dfm-button-heights

Two buttons of one row have different heights. It looks like a mistake, and it is one: a button was copied from another form.

Off by default: 2 findings in 24 sets of real source are too few to judge the rule (2 read, 2 right and worth a change).

## Wrong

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
    Height = 33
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
