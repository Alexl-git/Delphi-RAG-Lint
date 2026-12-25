---
rule: font-is-optional-in-windows
units: Vcl.Forms, Vcl.Graphics
---

# font-is-optional-in-windows

Windows installs this font only with some display languages, or when somebody adds the feature. On every other PC the text appears in another font.

## Wrong

```pascal
procedure SetListFont(AFont: TFont);
begin
  AFont.Name := 'Meiryo';
end;
```

## Right

```pascal
procedure SetListFont(AFont: TFont);
begin
  if Screen.Fonts.IndexOf('Meiryo') >= 0 then
    AFont.Name := 'Meiryo'
  else
    AFont.Name := 'Yu Gothic UI';
end;
```
