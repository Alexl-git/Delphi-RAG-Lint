---
rule: setfocus-in-formcreate
units: Vcl.Forms, Vcl.StdCtrls
scope: project
---

# setfocus-in-formcreate

In OnCreate the form is not visible yet, so SetFocus raises EInvalidOperation. ActiveControl says which control gets the focus when the form appears.

## Wrong

```pascal
unit LoginUnit;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TLoginForm = class(TForm)
    NameEdit: TEdit;
    procedure FormCreate(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TLoginForm.FormCreate(Sender: TObject);
begin
  NameEdit.SetFocus;
end;

end.
```

```dfm
object LoginForm: TLoginForm
  OnCreate = FormCreate
  object NameEdit: TEdit
  end
end
```

## Right

```pascal
unit LoginUnit;

interface

uses
  Vcl.Forms, Vcl.StdCtrls;

type
  TLoginForm = class(TForm)
    NameEdit: TEdit;
    procedure FormCreate(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TLoginForm.FormCreate(Sender: TObject);
begin
  ActiveControl := NameEdit;
end;

end.
```

```dfm
object LoginForm: TLoginForm
  OnCreate = FormCreate
  object NameEdit: TEdit
  end
end
```
