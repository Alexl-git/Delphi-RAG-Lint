---
rule: empty-argument-list
units: System.Classes
---

# empty-argument-list

Pascal calls a routine without parameters by its name. The brackets come from other languages and say nothing here.

## Wrong

```pascal
procedure ResetNames(ANames: TStrings);
begin
  ANames.Clear();
end;
```

## Right

```pascal
procedure ResetNames(ANames: TStrings);
begin
  ANames.Clear;
end;
```
