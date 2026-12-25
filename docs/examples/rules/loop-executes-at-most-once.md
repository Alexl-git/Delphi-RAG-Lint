---
rule: loop-executes-at-most-once
units: System.Classes
also: code-after-exit
---

# loop-executes-at-most-once

The body leaves the loop in its first statement, so only the first item is ever handled.

## Wrong

```pascal
procedure ShowNames(AList: TStrings);
var
  I: Integer;
begin
  for I := 0 to AList.Count - 1 do
  begin
    Break;
    Writeln(I, AList[I]);
  end;
end;
```

## Right

```pascal
procedure ShowNames(AList: TStrings);
var
  I: Integer;
begin
  for I := 0 to AList.Count - 1 do
    Writeln(I, AList[I]);
end;
```
