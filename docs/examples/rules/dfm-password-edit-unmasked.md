---
rule: dfm-password-edit-unmasked
scope: project
---

# dfm-password-edit-unmasked

Everybody who looks at the screen reads the password with the user, in the office and in every video meeting.

## Wrong

```pascal
unit LoginForms;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TLoginForm = class(TForm)
    PasswordEdit: TEdit;
  public
    function Password: string;
  end;

implementation

{$R *.dfm}

function TLoginForm.Password: string;
begin
  Result := PasswordEdit.Text;
end;

end.
```

```dfm
object LoginForm: TLoginForm
  object PasswordEdit: TEdit
    TabOrder = 0
  end
end
```

## Right

```pascal
unit LoginForms;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TLoginForm = class(TForm)
    PasswordEdit: TEdit;
  public
    function Password: string;
  end;

implementation

{$R *.dfm}

function TLoginForm.Password: string;
begin
  Result := PasswordEdit.Text;
end;

end.
```

```dfm
object LoginForm: TLoginForm
  object PasswordEdit: TEdit
    PasswordChar = '*'
    TabOrder = 0
  end
end
```
