---
rule: dfm-shortcut-known-key
scope: project
library: yes
---

# dfm-shortcut-known-key

The hand presses Ctrl+P to print, and the transfer stops. Keys that mean the same in every program are pressed without thinking.

## Wrong

```dfm
object OrderForm: TOrderForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object Actions: TActionList
    object PauseAction: TAction
      Caption = 'Pause'
      ShortCut = 16464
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
    object PauseAction: TAction
      Caption = 'Pause'
      ShortCut = 24656
    end
  end
end
```
