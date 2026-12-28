---
rule: dfm-command-text-twice
scope: project
---

# dfm-command-text-twice

Two buttons say Delete. One deletes a line, the other the whole order, and the user finds out by trying.

Off by default: 22 findings in 25 sets of real source, 21 of them in one code base: too few to judge the rule.

## Wrong

```pascal Orders.Form.pas
unit Orders.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    OrderDeleteButton: TButton;
    LineDeleteButton: TButton;
    procedure OrderDeleteButtonClick(Sender: TObject);
    procedure LineDeleteButtonClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.OrderDeleteButtonClick(Sender: TObject);
begin
  Caption := 'No order';
end;

procedure TOrderForm.LineDeleteButtonClick(Sender: TObject);
begin
  Caption := 'No line';
end;

end.
```

```dfm Orders.Form.dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Position = poScreenCenter
  object OrderDeleteButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Delete'
    TabOrder = 0
    OnClick = OrderDeleteButtonClick
  end
  object LineDeleteButton: TButton
    Left = 88
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Delete'
    TabOrder = 1
    OnClick = LineDeleteButtonClick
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
    OrderDeleteButton: TButton;
    LineDeleteButton: TButton;
    procedure OrderDeleteButtonClick(Sender: TObject);
    procedure LineDeleteButtonClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.OrderDeleteButtonClick(Sender: TObject);
begin
  Caption := 'No order';
end;

procedure TOrderForm.LineDeleteButtonClick(Sender: TObject);
begin
  Caption := 'No line';
end;

end.
```

```dfm Orders.Form.dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Position = poScreenCenter
  object OrderDeleteButton: TButton
    Left = 8
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Delete order'
    TabOrder = 0
    OnClick = OrderDeleteButtonClick
  end
  object LineDeleteButton: TButton
    Left = 88
    Top = 8
    Width = 75
    Height = 25
    Caption = 'Delete line'
    TabOrder = 1
    OnClick = LineDeleteButtonClick
  end
end
```
