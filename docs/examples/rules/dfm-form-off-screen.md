---
rule: dfm-form-off-screen
scope: project
---

# dfm-form-off-screen

The programmer had two monitors and saved the form on the second one. On a computer with one monitor the window opens where nobody can see it, and a dialog then blocks the program.

Off by default: 1 finding in 25 sets of real source is too few to judge the rule (read, right).

## Wrong

```pascal Orders.Form.pas
unit Orders.Form;

interface

uses
  Vcl.Forms;

type
  TOrderForm = class(TForm)
    procedure Reload;
  end;

implementation

{$R *.dfm}

procedure TOrderForm.Reload;
begin
  Caption := 'Orders of today';
end;

end.
```

```dfm Orders.Form.dfm
object OrderForm: TOrderForm
  Left = 2210
  Top = 140
  BorderStyle = bsDialog
  Caption = 'Orders'
  ClientHeight = 300
  ClientWidth = 400
end
```

## Right

```pascal Orders.Form.pas
unit Orders.Form;

interface

uses
  Vcl.Forms;

type
  TOrderForm = class(TForm)
    procedure Reload;
  end;

implementation

{$R *.dfm}

procedure TOrderForm.Reload;
begin
  Caption := 'Orders of today';
end;

end.
```

```dfm Orders.Form.dfm
object OrderForm: TOrderForm
  Left = 2210
  Top = 140
  BorderStyle = bsDialog
  Caption = 'Orders'
  Position = poScreenCenter
  ClientHeight = 300
  ClientWidth = 400
end
```
