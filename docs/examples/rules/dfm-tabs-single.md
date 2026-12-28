---
rule: dfm-tabs-single
scope: project
library: yes
---

# dfm-tabs-single

A single tab promises other pages. The user clicks on it, nothing happens, and the row costs height. Take a panel until there is a second page.

Off by default: 9 findings in 23 sets of real source, all true, are too few to judge the rule.

## Wrong

```dfm
object OptionsForm: TOptionsForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object Pages: TPageControl
    Left = 8
    Top = 8
    Width = 300
    Height = 100
    Anchors = [akLeft, akTop, akRight, akBottom]
    object GeneralSheet: TTabSheet
      Caption = 'General'
    end
  end
end
```

## Right

```dfm
object OptionsForm: TOptionsForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object GeneralPanel: TPanel
    Left = 8
    Top = 8
    Width = 300
    Height = 100
    Anchors = [akLeft, akTop, akRight, akBottom]
  end
end
```
