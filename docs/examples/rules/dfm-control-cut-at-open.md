---
rule: dfm-control-cut-at-open
scope: project
library: yes
---

# dfm-control-cut-at-open

The form was made narrower after the field was placed. The window opens with 320 pixels inside, and the field ends at 333: its right border and the end of a long text are cut off. The user sees them only after pulling the window wider.

## Wrong

```dfm
object NoteForm: TNoteForm
  ClientHeight = 72
  ClientWidth = 320
  object NoteEdit: TEdit
    Left = 4
    Top = 32
    Width = 329
    Height = 21
    Text = 'Note'
  end
end
```

## Right

```dfm
object NoteForm: TNoteForm
  ClientHeight = 72
  ClientWidth = 320
  object NoteEdit: TEdit
    Left = 4
    Top = 32
    Width = 312
    Height = 21
    Text = 'Note'
  end
end
```
