---
rule: msg-question-buttons
units: System.SysUtils, System.Classes, System.UITypes, Vcl.Dialogs
scope: project
---

# msg-question-buttons

The text tells something, and the user has to answer Yes or No. He cannot know what Yes does.

Off by default: 12 findings in 24 sets of real source are too few to judge the rule (12 read, 12 right and worth a change).

## Wrong

```pascal
procedure SaveOrders(AOrders: TStrings; const AFileName: string);
begin
  if MessageDlg('The list was changed.', mtConfirmation, [mbYes, mbNo], 0) = mrYes then
    AOrders.SaveToFile(AFileName, TEncoding.UTF8);
end;
```

## Right

```pascal
procedure SaveOrders(AOrders: TStrings; const AFileName: string);
begin
  if MessageDlg('The list was changed. Save it?', mtConfirmation, [mbYes, mbNo], 0) = mrYes then
    AOrders.SaveToFile(AFileName, TEncoding.UTF8);
end;
```
