---
rule: dfm-radio-count
scope: project
library: yes
---

# dfm-radio-count

Nine round buttons fill the window, and the eye has to go through all of them. A list takes one line and grows without a new layout.

Off by default: 28 findings in 23 sets of real source were read. All are true, but most stand in demo programs and few are worth a change.

## Wrong

```dfm
object ColourForm: TColourForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object ColourGroup: TRadioGroup
    Left = 8
    Top = 8
    Width = 120
    Height = 100
    Caption = 'Colour'
    ItemIndex = 0
    Items.Strings = (
      'Black'
      'White'
      'Red'
      'Green'
      'Blue'
      'Yellow'
      'Grey'
      'Brown'
      'Orange')
    OnClick = ColourChange
  end
end
```

## Right

```dfm
object ColourForm: TColourForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object ColourBox: TComboBox
    Left = 8
    Top = 8
    Width = 120
    Height = 21
    Style = csDropDownList
    ItemIndex = 0
    Items.Strings = (
      'Black'
      'White'
      'Red'
      'Green'
      'Blue'
      'Yellow'
      'Grey'
      'Brown'
      'Orange')
    OnClick = ColourChange
  end
end
```
