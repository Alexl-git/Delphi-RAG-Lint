---
rule: onchange-assigns-own-control
scope: project
---

# onchange-assigns-own-control

Assigning the control in its own change handler raises the event again. The handler calls itself, or the cursor jumps while the user types.

## Wrong

```pascal Orders.Form.pas
unit Orders.Form;

interface

uses
  System.SysUtils, System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    CodeEdit: TEdit;
    procedure CodeEditChange(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.CodeEditChange(Sender: TObject);
begin
  CodeEdit.Text := UpperCase(CodeEdit.Text);
end;

end.
```

```dfm Orders.Form.dfm
object OrderForm: TOrderForm
  object CodeEdit: TEdit
    OnChange = CodeEditChange
  end
end
```

## Right

```pascal Orders.Form.pas
unit Orders.Form;

interface

uses
  System.SysUtils, System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    CodeEdit: TEdit;
    procedure CodeEditChange(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.CodeEditChange(Sender: TObject);
begin
  if CodeEdit.Text <> UpperCase(CodeEdit.Text) then
    CodeEdit.Text := UpperCase(CodeEdit.Text);
end;

end.
```

```dfm Orders.Form.dfm
object OrderForm: TOrderForm
  object CodeEdit: TEdit
    OnChange = CodeEditChange
  end
end
```
