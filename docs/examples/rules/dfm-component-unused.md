---
rule: dfm-component-unused
scope: project
library: yes
---

# dfm-component-unused

Nobody knows whether the timer is needed. Nothing uses it, but nobody dares to delete it, and it is created with every start.

## Wrong

```dfm
object MainForm: TMainForm
  object SaveAction: TAction
    Caption = 'Save'
  end
  object SaveButton: TButton
    Action = SaveAction
  end
  object OldTimer: TTimer
    Interval = 500
  end
end
```

## Right

```dfm
object MainForm: TMainForm
  object SaveAction: TAction
    Caption = 'Save'
  end
  object SaveButton: TButton
    Action = SaveAction
  end
end
```
