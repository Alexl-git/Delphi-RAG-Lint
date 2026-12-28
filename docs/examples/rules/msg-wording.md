---
rule: msg-wording
units: Vcl.Dialogs
scope: project
---

# msg-wording

The user typed a zero, and the program speaks of something illegal. Say what is wrong and what helps, in a normal voice.

Off by default: 25 findings in 23 sets of real source were read, about 20 are right. The wording of a message is partly taste.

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
