---
rule: font-needs-office
---

# font-needs-office

The font came to the developer's PC with Office. On a PC without Office, a server or a terminal, Windows shows another font and the layout changes.

## Wrong

```dfm
object LetterForm: TLetterForm
  Caption = 'Letter'
  Font.Height = -13
  Font.Name = 'Garamond'
end
```

## Right

```dfm
object LetterForm: TLetterForm
  Caption = 'Letter'
  Font.Height = -13
  Font.Name = 'Times New Roman'
end
```
