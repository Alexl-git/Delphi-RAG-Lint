---
rule: msg-icon
units: Vcl.Dialogs, System.UITypes
scope: project
---

# msg-icon

The blue i says that all is well, so the user closes the box without reading it. The order was not loaded, and somebody notices it a day later.

Off by default: 19 findings in 23 sets of real source, all true, are too few to judge the rule.

## Wrong

```pascal
procedure ReportMissing(const AFileName: string);
begin
  MessageDlg('Cannot open the file ' + AFileName, mtInformation, [mbOK], 0);
end;
```

## Right

```pascal
procedure ReportMissing(const AFileName: string);
begin
  MessageDlg('Cannot open the file ' + AFileName, mtError, [mbOK], 0);
end;
```
