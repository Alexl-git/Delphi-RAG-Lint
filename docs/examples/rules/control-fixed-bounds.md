---
rule: control-fixed-bounds
units: Vcl.StdCtrls
---

# control-fixed-bounds

The numbers fit the screen of the developer. At 150 percent the button is too small for its text. ScaleValue calculates the size for the real screen.

## Wrong

```pascal
procedure PrepareButton(AButton: TButton);
begin
  AButton.Caption := 'Save';
  AButton.Width := 75;
end;
```

## Right

```pascal
procedure PrepareButton(AButton: TButton);
const
  ButtonWidth = 75;
begin
  AButton.Caption := 'Save';
  AButton.Width := AButton.ScaleValue(ButtonWidth);
end;
```

## Delphi 5

There is no ScaleValue. Use `MulDiv(ButtonWidth, Screen.PixelsPerInch, 96)`.
