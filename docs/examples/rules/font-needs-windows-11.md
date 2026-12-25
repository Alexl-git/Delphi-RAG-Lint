---
rule: font-needs-windows-11
---

# font-needs-windows-11

On Windows 10 the font is not there. Windows shows another one with other widths, so texts are cut off or lines break elsewhere. The developer, who works on Windows 11, does not see it.

## Wrong

```dfm
object TitleForm: TTitleForm
  Caption = 'Orders'
  Font.Height = -16
  Font.Name = 'Segoe UI Variable Display'
end
```

## Right

```dfm
object TitleForm: TTitleForm
  Caption = 'Orders'
  Font.Height = -16
  Font.Name = 'Segoe UI'
end
```
