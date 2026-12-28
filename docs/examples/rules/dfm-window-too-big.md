---
rule: dfm-window-too-big
scope: project
library: yes
---

# dfm-window-too-big

On the screen of the developer the window fits. On a notebook the row with OK and Cancel is below the edge of the screen, and the border cannot be moved.

Off by default: 12 findings in 23 sets of real source, all true, are too few to judge the rule.

## Wrong

```dfm
object ReportForm: TReportForm
  BorderStyle = bsDialog
  ClientHeight = 900
  ClientWidth = 700
  Font.Height = -11
  Font.Name = 'Tahoma'
  PixelsPerInch = 96
  Position = poScreenCenter
end
```

## Right

```dfm
object ReportForm: TReportForm
  BorderStyle = bsSizeable
  ClientHeight = 900
  ClientWidth = 700
  Font.Height = -11
  Font.Name = 'Tahoma'
  PixelsPerInch = 96
  Position = poScreenCenter
end
```
