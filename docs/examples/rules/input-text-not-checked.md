---
rule: input-text-not-checked
scope: project
---

# input-text-not-checked

The user types "12 pcs" and gets "'12 pcs' is not a valid integer value". What the program had already done before that line stays half done.

## Wrong

```pascal Orders.Form.pas
unit Orders.Form;

interface

uses
  System.Classes, System.SysUtils, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    CountEdit: TEdit;
    SaveButton: TButton;
    procedure SaveButtonClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.SaveButtonClick(Sender: TObject);
begin
  SaveButton.Enabled := False;
  Tag := StrToInt(CountEdit.Text);
end;

end.
```

```dfm Orders.Form.dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Position = poScreenCenter
  object CountEdit: TEdit
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    TabOrder = 0
  end
  object SaveButton: TButton
    Left = 8
    Top = 40
    Width = 75
    Height = 25
    Caption = 'Save'
    TabOrder = 1
    OnClick = SaveButtonClick
  end
end
```

## Right

```pascal Orders.Form.pas
unit Orders.Form;

interface

uses
  System.Classes, System.SysUtils, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    CountEdit: TEdit;
    SaveButton: TButton;
    procedure SaveButtonClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.SaveButtonClick(Sender: TObject);
var
  LCount: Integer;
begin
  if not TryStrToInt(CountEdit.Text, LCount) then
  begin
    CountEdit.SetFocus;
    Exit;
  end;
  SaveButton.Enabled := False;
  Tag := LCount;
end;

end.
```

```dfm Orders.Form.dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Position = poScreenCenter
  object CountEdit: TEdit
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    TabOrder = 0
  end
  object SaveButton: TButton
    Left = 8
    Top = 40
    Width = 75
    Height = 25
    Caption = 'Save'
    TabOrder = 1
    OnClick = SaveButtonClick
  end
end
```

## Delphi 5

Delphi 5 has no TryStrToInt. Use Val(CountEdit.Text, Count, ErrorAt) and look at ErrorAt, or StrToIntDef with a value that cannot be typed.
