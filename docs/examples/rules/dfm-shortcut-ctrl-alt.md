---
rule: dfm-shortcut-ctrl-alt
scope: project
library: yes
---

# dfm-shortcut-ctrl-alt

Ctrl+Alt is the same as AltGr. On a German keyboard AltGr+E types the euro sign; in this program it opens a window instead.

Off by default: 13 findings in 24 sets of real source are too few to judge the rule (13 read, 13 right and worth a change).

## Wrong

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Menu = MainMenu
  object MainMenu: TMainMenu
    object ExportItem: TMenuItem
      Caption = 'Export...'
      ShortCut = 49221
      OnClick = ExportItemClick
    end
  end
end
```

## Right

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Menu = MainMenu
  object MainMenu: TMainMenu
    object ExportItem: TMenuItem
      Caption = 'Export...'
      ShortCut = 24645
      OnClick = ExportItemClick
    end
  end
end
```
