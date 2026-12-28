---
rule: dfm-dialog-no-escape
scope: project
library: yes
---

# dfm-dialog-no-escape

Everybody presses Esc to leave a dialog without a change. Here nothing happens: `ModalResult = 2` says what a click means, only `Cancel = True` makes the button hear the key.

On by default. In 25 sets of real source 123 findings; 30 were read, 27 of them were right and worth a change.

## Wrong

```pascal
unit RenameDialogs;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TRenameDialog = class(TForm)
    OkButton: TButton;
    CancelButton: TButton;
  end;

implementation

{$R *.dfm}

end.
```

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
    Caption = 'Cancel'
    ModalResult = 2
  end
end
```

## Right

```pascal
unit RenameDialogs;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TRenameDialog = class(TForm)
    OkButton: TButton;
    CancelButton: TButton;
  end;

implementation

{$R *.dfm}

end.
```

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
