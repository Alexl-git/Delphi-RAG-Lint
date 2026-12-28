---
rule: modal-form-not-freed
scope: project
---

# modal-form-not-freed

The owner frees the dialog, but only when the program ends. After a day of work there are 200 hidden dialogs in memory, each with its window handles.

Off by default: 1 finding in 25 sets of real source is too few to judge the rule.

## Wrong

```pascal Ask.Form.pas
unit Ask.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TAskForm = class(TForm)
    NameEdit: TEdit;
    OkButton: TButton;
    CancelButton: TButton;
  end;

function AskName(const AOld: string): string;

implementation

{$R *.dfm}

uses
  Vcl.Controls;

function AskName(const AOld: string): string;
var
  LForm: TAskForm;
begin
  Result := AOld;
  LForm := TAskForm.Create(Application);
  if LForm.ShowModal = mrOk then
    Result := LForm.NameEdit.Text;
end;

end.
```

```dfm Ask.Form.dfm
object AskForm: TAskForm
  BorderStyle = bsDialog
  Caption = 'Name'
  Position = poScreenCenter
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    TabOrder = 0
  end
  object OkButton: TButton
    Left = 8
    Top = 40
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 1
  end
  object CancelButton: TButton
    Left = 88
    Top = 40
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 2
  end
end
```

## Right

```pascal Ask.Form.pas
unit Ask.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TAskForm = class(TForm)
    NameEdit: TEdit;
    OkButton: TButton;
    CancelButton: TButton;
  end;

function AskName(const AOld: string): string;

implementation

{$R *.dfm}

uses
  Vcl.Controls;

function AskName(const AOld: string): string;
var
  LForm: TAskForm;
begin
  Result := AOld;
  LForm := TAskForm.Create(nil);
  try
    if LForm.ShowModal = mrOk then
      Result := LForm.NameEdit.Text;
  finally
    LForm.Free;
  end;
end;

end.
```

```dfm Ask.Form.dfm
object AskForm: TAskForm
  BorderStyle = bsDialog
  Caption = 'Name'
  Position = poScreenCenter
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    TabOrder = 0
  end
  object OkButton: TButton
    Left = 8
    Top = 40
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 1
  end
  object CancelButton: TButton
    Left = 88
    Top = 40
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 2
  end
end
```
