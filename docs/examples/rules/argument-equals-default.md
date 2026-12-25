---
rule: argument-equals-default
scope: project
---

# argument-equals-default

The parameter has this value anyway. The reader wonders what False means here and why somebody wrote it.

## Wrong

```pascal
procedure PrintPage(ANumber: Integer; ALandscape: Boolean = False);
begin
  Writeln(ANumber, ALandscape);
end;

procedure PrintFirstPage;
begin
  PrintPage(1, False);
end;
```

## Right

```pascal
procedure PrintPage(ANumber: Integer; ALandscape: Boolean = False);
begin
  Writeln(ANumber, ALandscape);
end;

procedure PrintFirstPage;
begin
  PrintPage(1);
end;
```
