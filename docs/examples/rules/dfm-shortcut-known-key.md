---
rule: dfm-shortcut-known-key
scope: project
library: yes
---

# dfm-shortcut-known-key

The hand presses Ctrl+P to print, and the transfer stops. Keys that mean the same in every program are pressed without thinking.

Off by default: 40 findings in 23 sets of real source were read. All are true, but only about 24 are worth a change; the users of a program may know its keys.

## Wrong

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  Menu = MainMenu
  object Actions: TActionList
    object PauseAction: TAction
      Caption = 'Pause'
      ShortCut = 16464
      OnExecute = PauseActionExecute
    end
  end
  object MainMenu: TMainMenu
    object PauseItem: TMenuItem
      Action = PauseAction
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
    object PauseAction: TAction
      Caption = 'Pause'
      ShortCut = 24656
      OnExecute = PauseActionExecute
    end
  end
  object MainMenu: TMainMenu
    object PauseItem: TMenuItem
      Action = PauseAction
    end
  end
end
```
