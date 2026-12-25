---
rule: component-hardcoded-color
units: Winapi.Windows, Vcl.Controls, Vcl.Graphics, Vcl.Themes
---

# component-hardcoded-color

In a dark style the component stays a white box, and its text is dark on dark. Ask the style for the colour.

## Wrong

```pascal
type
  TBadge = class(TCustomControl)
  protected
    procedure Paint; override;
  end;

procedure TBadge.Paint;
begin
  Canvas.Brush.Color := RGB(255, 255, 255);
  Canvas.FillRect(ClientRect);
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
  Canvas.Brush.Color := StyleServices.GetSystemColor(clWindow);
  Canvas.FillRect(ClientRect);
end;
```

## Delphi 5

There are no styles. Use the system colours: `Canvas.Brush.Color := clWindow`.
