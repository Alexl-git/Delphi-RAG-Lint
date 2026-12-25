---
rule: dfm-conflicting-accelerator
---

# dfm-conflicting-accelerator

Alt+S is there twice. The key only moves the focus from one button to the other, and the user who works without a mouse has to try.

## Wrong

```dfm
object EditForm: TEditForm
  object SaveButton: TButton
    Caption = '&Save'
    ModalResult = 1
  end
  object SearchButton: TButton
    Caption = '&Search'
    ModalResult = 4
  end
end
```

## Right

```dfm
object EditForm: TEditForm
  object SaveButton: TButton
    Caption = '&Save'
    ModalResult = 1
  end
  object SearchButton: TButton
    Caption = 'S&earch'
    ModalResult = 4
  end
end
```
