---
rule: dfm-hint-too-long
scope: project
library: yes
---

# dfm-hint-too-long

The VCL hides a hint after 2.5 seconds. The user is in the middle of the second line when the text goes away, and has to move the mouse out and in again.

## Wrong

```dfm
object ExportForm: TExportForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object KeepBox: TCheckBox
    Left = 8
    Top = 8
    Width = 200
    Height = 17
    Hint = 
      'If you switch this on, the program does not write over a file tha' +
      't exists, but gives the old one another name with the date and th' +
      'e time at its end before it saves'
    Caption = 'Keep the old file'
    ShowHint = True
  end
end
```

## Right

```dfm
object ExportForm: TExportForm
  ClientHeight = 120
  ClientWidth = 320
  Font.Height = -11
  Font.Name = 'Tahoma'
  object KeepBox: TCheckBox
    Left = 8
    Top = 8
    Width = 200
    Height = 17
    Hint = 'Renames an existing file before it saves the new one'
    Caption = 'Keep the old file'
    ShowHint = True
  end
end
```
