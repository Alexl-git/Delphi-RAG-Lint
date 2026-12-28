---
rule: msg-wording
units: Vcl.Dialogs
scope: project
---

# msg-wording

The user typed a zero, and the program speaks of something illegal. Say what is wrong and what helps, in a normal voice.

## Wrong

```pascal
procedure CheckAmount(AAmount: Integer);
begin
  if AAmount < 1 then
    ShowMessage('Illegal amount!!');
end;
```

## Right

```pascal
procedure CheckAmount(AAmount: Integer);
begin
  if AAmount < 1 then
    ShowMessage('The amount must be 1 or more.');
end;
```
