---
rule: item-index-not-checked
scope: project
---

# item-index-not-checked

The user presses Open before he has chosen a line and gets "List index out of bounds (-1)".

Off by default: 14 findings in 25 sets of real source are too few to judge the rule (14 read, 11 right and worth a change).

## Wrong

```pascal Orders.Form.pas
unit Orders.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    OrderList: TListBox;
    OpenButton: TButton;
    procedure OpenButtonClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.OpenButtonClick(Sender: TObject);
begin
  Caption := OrderList.Items[OrderList.ItemIndex];
end;

end.
```

```dfm Orders.Form.dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Position = poScreenCenter
  object OrderList: TListBox
    Left = 8
    Top = 8
    Width = 121
    Height = 97
    TabOrder = 0
  end
  object OpenButton: TButton
    Left = 8
    Top = 112
    Width = 75
    Height = 25
    Caption = 'Open'
    TabOrder = 1
    OnClick = OpenButtonClick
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
    OrderList: TListBox;
    OpenButton: TButton;
    procedure OpenButtonClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.OpenButtonClick(Sender: TObject);
begin
  if OrderList.ItemIndex >= 0 then
    Caption := OrderList.Items[OrderList.ItemIndex];
end;

end.
```

```dfm Orders.Form.dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Position = poScreenCenter
  object OrderList: TListBox
    Left = 8
    Top = 8
    Width = 121
    Height = 97
    TabOrder = 0
  end
  object OpenButton: TButton
    Left = 8
    Top = 112
    Width = 75
    Height = 25
    Caption = 'Open'
    TabOrder = 1
    OnClick = OpenButtonClick
  end
end
```
