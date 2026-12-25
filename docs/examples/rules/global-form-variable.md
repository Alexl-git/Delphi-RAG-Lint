---
rule: global-form-variable
units: Vcl.Forms
also: mutable-global-variable
---

# global-form-variable

A form variable at unit level invites every unit to use the one instance. It stays behind after the form is freed, and nothing says who has to free it.

## Wrong

```pascal
unit Ex_global_form_variable;

interface

uses
  Vcl.Forms;

type
  TFormOptions = class(TForm)
  end;

var
  OptionsForm: TFormOptions;

implementation

{$R *.dfm}

end.
```

```dfm
object FormOptions: TFormOptions
end
```

## Right

```pascal
unit Ex_global_form_variable;

interface

uses
  Vcl.Forms;

type
  TFormOptions = class(TForm)
  end;

procedure ShowOptions;

implementation

{$R *.dfm}

procedure ShowOptions;
var
  Form: TFormOptions;
begin
  Form := TFormOptions.Create(nil);
  try
    Form.ShowModal;
  finally
    Form.Free;
  end;
end;

end.
```

```dfm
object FormOptions: TFormOptions
end
```
