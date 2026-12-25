---
rule: font-not-from-windows
units: Vcl.Graphics
---

# font-not-from-windows

The font comes neither with Windows nor with Office. Here it is a typing error: the call raises no error, the text just appears in another font. A font of your own is missing in the same silent way when the setup forgets it.

## Wrong

```pascal
procedure SetTitleFont(AFont: TFont);
begin
  AFont.Name := 'SegoeUI';
end;
```

## Right

```pascal
procedure SetTitleFont(AFont: TFont);
begin
  AFont.Name := 'Segoe UI';
end;
```
