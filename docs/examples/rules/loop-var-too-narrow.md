---
rule: loop-var-too-narrow
units: System.Classes
---

# loop-var-too-narrow

A Byte counts to 255. With a longer list the counter wraps or raises a range error.

## Wrong

```pascal
procedure PrintAll(AList: TStrings);
var
  I: Byte;
begin
  for I := 0 to AList.Count - 1 do
    Writeln(I, ': ', AList[I]);
end;
```

## Right

```pascal
procedure PrintAll(AList: TStrings);
var
  I: Integer;
begin
  for I := 0 to AList.Count - 1 do
    Writeln(I, ': ', AList[I]);
end;
```
