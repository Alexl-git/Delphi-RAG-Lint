---
rule: dfm-dialog-position
scope: project
library: yes
---

# dfm-dialog-position

The program runs on the right screen, and its question appears on the left one, where the form stood in the designer. The user sees a program that does not answer.

## Wrong

```pascal
unit NameForms;

interface

uses
  System.Classes, Vcl.Controls, Vcl.StdCtrls, Vcl.Forms;

type
  TNameForm = class(TForm)
    NameEdit: TEdit;
    OkButton: TButton;
  public
    class function Ask: Boolean; static;
  end;

implementation

{$R *.dfm}

class function TNameForm.Ask: Boolean;
begin
  var Dialog := TNameForm.Create(nil);
  try
    Result := Dialog.ShowModal = mrOk;
  finally
    Dialog.Free;
  end;
end;

end.
```

```dfm
object NameForm: TNameForm
  Left = 240
  Top = 160
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 200
    Height = 21
  end
  object OkButton: TButton
    Left = 8
    Top = 48
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
  end
end
```

## Right

```pascal
unit NameForms;

interface

uses
  System.Classes, Vcl.Controls, Vcl.StdCtrls, Vcl.Forms;

type
  TNameForm = class(TForm)
    NameEdit: TEdit;
    OkButton: TButton;
  public
    class function Ask: Boolean; static;
  end;

implementation

{$R *.dfm}

class function TNameForm.Ask: Boolean;
begin
  var Dialog := TNameForm.Create(nil);
  try
    Result := Dialog.ShowModal = mrOk;
  finally
    Dialog.Free;
  end;
end;

end.
```

```dfm
object NameForm: TNameForm
  Left = 240
  Top = 160
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  Position = poOwnerFormCenter
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 200
    Height = 21
  end
  object OkButton: TButton
    Left = 8
    Top = 48
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
  end
end
```
