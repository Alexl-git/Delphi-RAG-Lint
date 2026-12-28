---
rule: msg-destructive-default
units: System.SysUtils, System.Classes, System.UITypes, Vcl.Dialogs
scope: project
---

# msg-destructive-default

Without another word in the call, Enter answers Yes. Who presses Enter by habit has deleted the order.

On by default. In 25 sets of real source 56 findings; 56 were read, 53 of them were right and worth a change.

## Wrong

```pascal
procedure DeleteOrder(AOrders: TStrings; AIndex: Integer);
begin
  if MessageDlg('Delete the order?', mtWarning, [mbYes, mbNo], 0) = mrYes then
    AOrders.Delete(AIndex);
end;
```

## Right

```pascal
procedure DeleteOrder(AOrders: TStrings; AIndex: Integer);
begin
  if MessageDlg('Delete the order?', mtWarning, [mbYes, mbNo], 0, mbNo) = mrYes then
    AOrders.Delete(AIndex);
end;
```
