---
rule: dfm-submenu-ellipsis
scope: project
library: yes
---

# dfm-submenu-ellipsis

Dots behind a menu text promise a window that asks for more. This item opens a submenu, and the arrow says that already.

Off by default: 2 findings in 24 sets of real source are too few to judge the rule (2 read, 2 right and worth a change).

## Wrong

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Menu = MainMenu
  object MainMenu: TMainMenu
    object ExportItem: TMenuItem
      Caption = 'Export...'
      object PdfItem: TMenuItem
        Caption = 'PDF'
        OnClick = PdfItemClick
      end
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
      Caption = 'Export'
      object PdfItem: TMenuItem
        Caption = 'PDF'
        OnClick = PdfItemClick
      end
    end
  end
end
```
