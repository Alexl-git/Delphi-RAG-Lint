---
rule: dfm-shortcut-alt-letter
scope: project
library: yes
---

# dfm-shortcut-alt-letter

Alt+F opens the File menu in every program. Here it starts the filter, because a shortcut comes before the underlined letter, and who works with the keyboard cannot open the menu.

Off by default: 4 findings in 23 sets of real source, all true, are too few to judge the rule.

## Wrong

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  Menu = MainMenu
  object Actions: TActionList
    object FilterAction: TAction
      Caption = 'Filter'
      ShortCut = 32838
      OnExecute = FilterActionExecute
    end
  end
  object MainMenu: TMainMenu
    object FileMenu: TMenuItem
      Caption = '&File'
      object FilterItem: TMenuItem
        Action = FilterAction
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
  Font.Height = -11
  Font.Name = 'Tahoma'
  Menu = MainMenu
  object Actions: TActionList
    object FilterAction: TAction
      Caption = 'Filter'
      ShortCut = 24646
      OnExecute = FilterActionExecute
    end
  end
  object MainMenu: TMainMenu
    object FileMenu: TMenuItem
      Caption = '&File'
      object FilterItem: TMenuItem
        Action = FilterAction
      end
    end
  end
end
```
