---
rule: dfm-default-component-name
---

# dfm-default-component-name

What does Button1 do? The reader has to open the form to find out, and in a form with twelve buttons the wrong one is changed.

## Wrong

```pascal
unit EditForms;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TEditForm = class(TForm)
    Button1: TButton;
  public
    procedure LockForm;
  end;

implementation

{$R *.dfm}

procedure TEditForm.LockForm;
begin
  Button1.Enabled := False;
end;

end.
```

```dfm
object EditForm: TEditForm
  object Button1: TButton
    Caption = 'Save'
  end
end
```

## Right

```pascal
unit EditForms;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TEditForm = class(TForm)
    SaveButton: TButton;
  public
    procedure LockForm;
  end;

implementation

{$R *.dfm}

procedure TEditForm.LockForm;
begin
  SaveButton.Enabled := False;
end;

end.
```

```dfm
object EditForm: TEditForm
  object SaveButton: TButton
    Caption = 'Save'
  end
end
```
