---
rule: dfm-god-handler
config: {"thresholds": {"dfm-god-handler": 3}}
---

# dfm-god-handler

One routine for everything has to find out first who called it. Each new button makes the chain of ifs longer. A routine for each button is named after what it does.

## Wrong

```dfm
object MainForm: TMainForm
  OnShow = HandleAll
  object SaveButton: TButton
    Caption = 'Save'
    OnClick = HandleAll
  end
  object NameEdit: TEdit
    OnChange = HandleAll
    OnExit = HandleAll
  end
end
```

## Right

```dfm
object MainForm: TMainForm
  OnShow = LoadCustomer
  object SaveButton: TButton
    Caption = 'Save'
    OnClick = SaveCustomer
  end
  object NameEdit: TEdit
    OnChange = MarkAsChanged
    OnExit = CheckName
  end
end
```
