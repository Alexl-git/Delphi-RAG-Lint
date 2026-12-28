---
rule: dfm-icon-button-no-hint
scope: project
library: yes
---

# dfm-icon-button-no-hint

The button shows a picture and says nothing. A new user has to press it to learn what it does, and a screen reader has nothing to read out.

On by default. In 25 sets of real source 202 findings; 26 were read, 25 of them were right and worth a change.

## Wrong

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  object PrintButton: TSpeedButton
    Left = 8
    Top = 8
    Width = 23
    Height = 22
    Glyph.Data = {
      0A0B0C0D}
    OnClick = PrintButtonClick
  end
end
```

## Right

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  object PrintButton: TSpeedButton
    Left = 8
    Top = 8
    Width = 23
    Height = 22
    Hint = 'Print the order'
    Glyph.Data = {
      0A0B0C0D}
    OnClick = PrintButtonClick
  end
end
```
