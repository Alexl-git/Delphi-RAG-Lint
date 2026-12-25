---
rule: default-parameter
---

# default-parameter

The caller does not see that there is a choice, and a new default changes all old calls without a message. Two routines with clear names have no hidden value.

## Wrong

```pascal
procedure PrintPage(ANumber: Integer; ACopies: Integer = 1);
begin
  Writeln(ANumber, ' x ', ACopies);
end;
```

## Right

```pascal
procedure PrintCopies(ANumber, ACopies: Integer);
begin
  Writeln(ANumber, ' x ', ACopies);
end;

procedure PrintPage(ANumber: Integer);
begin
  PrintCopies(ANumber, 1);
end;
```
