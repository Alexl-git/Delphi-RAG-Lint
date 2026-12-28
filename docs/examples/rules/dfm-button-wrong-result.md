---
rule: dfm-button-wrong-result
scope: project
---

# dfm-button-wrong-result

The user presses Cancel, and the dialog answers OK: what he wanted to throw away is saved. It happens when a button is copied and only its text is changed.

Off by default: no finding in 25 sets of real source, so there is nothing to judge the rule by.

## Wrong

```pascal Orders.Dialog.pas
unit Orders.Dialog;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderDialog = class(TForm)
    CancelButton: TButton;
    OkButton: TButton;
  end;

implementation

{$R *.dfm}

end.
```

```dfm Orders.Dialog.dfm
object OrderDialog: TOrderDialog
  BorderStyle = bsDialog
  Caption = 'Order'
  Position = poScreenCenter
  object CancelButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 1
  end
  object OkButton: TButton
    Left = 88
    Top = 8
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 1
  end
end
```

## Right

```pascal Orders.Dialog.pas
unit Orders.Dialog;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderDialog = class(TForm)
    CancelButton: TButton;
    OkButton: TButton;
  end;

implementation

{$R *.dfm}

end.
```

```dfm Orders.Dialog.dfm
object OrderDialog: TOrderDialog
  BorderStyle = bsDialog
  Caption = 'Order'
  Position = poScreenCenter
  object CancelButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
  end
  object OkButton: TButton
    Left = 88
    Top = 8
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 1
  end
end
```
