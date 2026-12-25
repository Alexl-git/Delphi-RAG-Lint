---
rule: boolean-flag-parameter
---

# boolean-flag-parameter

PrintOrder(7, True) - what is True? The caller has to look it up, and inside there are two routines in one. Two names say it.

## Wrong

```pascal
procedure PrintOrder(ANumber: Integer; ADraft: Boolean);
begin
  if ADraft then
    Writeln('Draft of order ', ANumber)
  else
    Writeln('Order ', ANumber);
end;
```

## Right

```pascal
procedure PrintOrder(ANumber: Integer);
begin
  Writeln('Order ', ANumber);
end;

procedure PrintDraft(ANumber: Integer);
begin
  Writeln('Draft of order ', ANumber);
end;
```
