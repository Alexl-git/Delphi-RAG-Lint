---
rule: dfm-control-never-on
scope: project
---

# dfm-control-never-on

The button is grey for ever. The user looks for the condition that turns it on, and there is none.

## Wrong

```pascal Orders.Form.pas
unit Orders.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    PrintButton: TButton;
    procedure PrintButtonClick(Sender: TObject);
    procedure FormShow(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.FormShow(Sender: TObject);
begin
  Caption := 'Orders of today';
end;

procedure TOrderForm.PrintButtonClick(Sender: TObject);
begin
  Print;
end;

end.
```

```dfm Orders.Form.dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Position = poScreenCenter
  OnShow = FormShow
  object PrintButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Print'
    Enabled = False
    OnClick = PrintButtonClick
  end
end
```

## Right

```pascal Orders.Form.pas
unit Orders.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    PrintButton: TButton;
    procedure PrintButtonClick(Sender: TObject);
    procedure FormShow(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.FormShow(Sender: TObject);
begin
  Caption := 'Orders of today';
  PrintButton.Enabled := True;
end;

procedure TOrderForm.PrintButtonClick(Sender: TObject);
begin
  Print;
end;

end.
```

```dfm Orders.Form.dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Position = poScreenCenter
  OnShow = FormShow
  object PrintButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Print'
    Enabled = False
    OnClick = PrintButtonClick
  end
end
```
