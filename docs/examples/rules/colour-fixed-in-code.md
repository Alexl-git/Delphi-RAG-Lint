---
rule: colour-fixed-in-code
units: System.Types, Vcl.Controls, Vcl.Graphics, Vcl.Forms, Vcl.StdCtrls
---

# colour-fixed-in-code

In a dark style the background stays yellow and the text turns white. Where one colour is set, the other belongs beside it.

## Wrong

```pascal
type
  TOrderForm = class(TForm)
    NameEdit: TEdit;
    procedure ShowRequired;
  end;

procedure TOrderForm.ShowRequired;
begin
  NameEdit.Color:= clYellow;
end;
```

## Right

```pascal
type
  TOrderForm = class(TForm)
    NameEdit: TEdit;
    procedure ShowRequired;
  end;

procedure TOrderForm.ShowRequired;
begin
  NameEdit.Color:= clYellow;
  NameEdit.Font.Color:= clBlack;
end;
```
