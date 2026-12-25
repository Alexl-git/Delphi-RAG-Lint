---
rule: component-fixed-pixels
units: Vcl.Controls
---

# component-fixed-pixels

Twenty pixels are readable on a normal screen and tiny on a 4K one. ScaleValue turns the number of the design into the number for this screen.

## Wrong

```pascal
type
  TBadge = class(TCustomControl)
  protected
    procedure Paint; override;
  end;

procedure TBadge.Paint;
begin
  Canvas.Ellipse(0, 0, 20, 20);
end;
```

## Right

```pascal
type
  TBadge = class(TCustomControl)
  protected
    procedure Paint; override;
  end;

procedure TBadge.Paint;
begin
  Canvas.Ellipse(0, 0, ScaleValue(20), ScaleValue(20));
end;
```

## Delphi 5

There is no ScaleValue. Use `MulDiv(20, Screen.PixelsPerInch, 96)`.
