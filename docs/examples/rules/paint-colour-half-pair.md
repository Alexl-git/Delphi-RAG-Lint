---
rule: paint-colour-half-pair
units: System.Types, Vcl.Controls, Vcl.Graphics, Vcl.Forms, Vcl.StdCtrls
---

# paint-colour-half-pair

With a dark style the control prepares a white text colour; the handler puts yellow behind it, and the line cannot be read.

## Wrong

```pascal
type
  TOrderForm = class(TForm)
    OrderList: TListBox;
    procedure OrderListDrawItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
  end;

procedure TOrderForm.OrderListDrawItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
begin
  OrderList.Canvas.Brush.Color:= clYellow;
  OrderList.Canvas.TextRect(Rect, Rect.Left, Rect.Top, OrderList.Items[Index]);
end;
```

## Right

```pascal
type
  TOrderForm = class(TForm)
    OrderList: TListBox;
    procedure OrderListDrawItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
  end;

procedure TOrderForm.OrderListDrawItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
begin
  OrderList.Canvas.Brush.Color:= clYellow;
  OrderList.Canvas.Font.Color:= clBlack;
  OrderList.Canvas.TextRect(Rect, Rect.Left, Rect.Top, OrderList.Items[Index]);
end;
```
