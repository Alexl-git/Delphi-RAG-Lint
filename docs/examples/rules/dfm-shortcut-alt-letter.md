---
rule: dfm-shortcut-alt-letter
scope: project
library: yes
---

# dfm-shortcut-alt-letter

Alt+F opens the File menu in every program. Here it starts the filter, because a shortcut comes before the underlined letter, and who works with the keyboard cannot open the menu.

## Wrong

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object Actions: TActionList
    object FilterAction: TAction
      Caption = 'Filter'
      ShortCut = 32838
    end
  end
  object MainMenu: TMainMenu
    object FileMenu: TMenuItem
      Caption = '&File'
    end
  end
end
```

## Right

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object Actions: TActionList
    object FilterAction: TAction
      Caption = 'Filter'
      ShortCut = 24646
    end
  end
  object MainMenu: TMainMenu
    object FileMenu: TMenuItem
      Caption = '&File'
    end
  end
end
```
