---
rule: dfm-hint-inactive
---

# dfm-hint-inactive

Somebody wrote a help text for the user, and nobody will ever see it, because both switches for hints are off.

## Wrong

```dfm
object MainForm: TMainForm
  object SaveButton: TButton
    Action = SaveAction
    Hint = 'Saves the order and closes the window'
    ParentShowHint = False
    ShowHint = False
  end
end
```

## Right

```dfm
object MainForm: TMainForm
  object SaveButton: TButton
    Action = SaveAction
    Hint = 'Saves the order and closes the window'
    ParentShowHint = False
    ShowHint = True
  end
end
```
