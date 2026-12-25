---
rule: dfm-conflicting-shortcut
---

# dfm-conflicting-shortcut

Two actions want Ctrl+S (16467). Only the first one ever gets it, and nobody finds out why the key does not search.

## Wrong

```dfm
object MainForm: TMainForm
  object Actions: TActionList
    object SaveAction: TAction
      Caption = 'Save'
      ShortCut = 16467
    end
    object SearchAction: TAction
      Caption = 'Search'
      ShortCut = 16467
    end
  end
end
```

## Right

```dfm
object MainForm: TMainForm
  object Actions: TActionList
    object SaveAction: TAction
      Caption = 'Save'
      ShortCut = 16467
    end
    object SearchAction: TAction
      Caption = 'Search'
      ShortCut = 16454
    end
  end
end
```
