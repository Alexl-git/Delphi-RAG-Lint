---
rule: msg-ok-cancel-question
units: System.SysUtils, System.Classes, System.UITypes, Vcl.Dialogs
scope: project
---

# msg-ok-cancel-question

A question for yes or no, and the buttons are OK and Cancel. Does Cancel mean "do not sort" or "stop everything"?

On by default. In 25 sets of real source 44 findings; 44 were read, 42 of them were right and worth a change.

## Wrong

```pascal
procedure SortOrders(AOrders: TStringList);
begin
  if MessageDlg('Sort the orders by number?', mtConfirmation, [mbOK, mbCancel], 0) = mrOk then
    AOrders.Sort;
end;
```

## Right

```pascal
procedure SortOrders(AOrders: TStringList);
begin
  if MessageDlg('Sort the orders by number?', mtConfirmation, [mbYes, mbNo], 0) = mrYes then
    AOrders.Sort;
end;
```
