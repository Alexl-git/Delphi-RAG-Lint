---
rule: dfm-resize-leaves-empty
scope: project
---

# dfm-resize-leaves-empty

The user makes the window larger to see more orders, and gets a grey area beside the same few lines.

## Wrong

```pascal Orders.Form.pas
unit Orders.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.Grids;

type
  TOrderForm = class(TForm)
    OrderGrid: TStringGrid;
  public
    procedure ShowOrders(ACount: Integer);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.ShowOrders(ACount: Integer);
begin
  OrderGrid.RowCount := ACount + 1;
end;

end.
```

```dfm Orders.Form.dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  ClientHeight = 300
  ClientWidth = 400
  Position = poScreenCenter
  object OrderGrid: TStringGrid
    Left = 0
    Top = 0
    Width = 400
    Height = 300
  end
end
```

## Right

```pascal Orders.Form.pas
unit Orders.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.Grids;

type
  TOrderForm = class(TForm)
    OrderGrid: TStringGrid;
  public
    procedure ShowOrders(ACount: Integer);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.ShowOrders(ACount: Integer);
begin
  OrderGrid.RowCount := ACount + 1;
end;

end.
```

```dfm Orders.Form.dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  ClientHeight = 300
  ClientWidth = 400
  Position = poScreenCenter
  object OrderGrid: TStringGrid
    Left = 0
    Top = 0
    Width = 400
    Height = 300
    Align = alClient
  end
end
```
