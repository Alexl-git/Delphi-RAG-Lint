---
rule: dfm-target-too-small
scope: project
library: yes
---

# dfm-target-too-small

A target of 12 pixels is hard to hit with a mouse and impossible with a finger.

Off by default: 5 findings in 24 sets of real source are too few to judge the rule (5 read, 5 right and worth a change).

## Wrong

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  object NextButton: TSpeedButton
    Left = 8
    Top = 8
    Width = 12
    Height = 12
    Hint = 'Next order'
    OnClick = NextButtonClick
  end
end
```

## Right

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  object NextButton: TSpeedButton
    Left = 8
    Top = 8
    Width = 23
    Height = 22
    Hint = 'Next order'
    OnClick = NextButtonClick
  end
end
```
