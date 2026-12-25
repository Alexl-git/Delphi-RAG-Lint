---
rule: loop-control-flag
---

# loop-control-flag

A flag that only ends the loop has to be followed through condition and body. Break says where the loop ends.

## Wrong

```pascal
procedure FindFirst(const AValues: array of Integer);
var
  I: Integer;
  Done: Boolean;
begin
  I := 0;
  Done := False;
  while (I <= High(AValues)) and not Done do
  begin
    if AValues[I] < 0 then
      Done := True;
    Inc(I);
  end;
  Writeln(I);
end;
```

## Right

```pascal
procedure FindFirst(const AValues: array of Integer);
var
  I: Integer;
begin
  I := 0;
  while I <= High(AValues) do
  begin
    Inc(I);
    if AValues[I - 1] < 0 then
      Break;
  end;
  Writeln(I);
end;
```
