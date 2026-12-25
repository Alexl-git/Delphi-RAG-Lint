---
rule: split-variable
---

# split-variable

One variable for two purposes makes the reader follow its value through the routine. Two names say what each one holds.

## Wrong

```pascal
procedure Report(AWidth, AHeight: Integer);
var
  Temp: Integer;
begin
  Temp := AWidth * AHeight;
  Writeln(Temp);
  Temp := 2 * (AWidth + AHeight);
  Writeln(Temp);
end;
```

## Right

```pascal
procedure Report(AWidth, AHeight: Integer);
var
  Area, Perimeter: Integer;
begin
  Area := AWidth * AHeight;
  Writeln(Area);
  Perimeter := 2 * (AWidth + AHeight);
  Writeln(Perimeter);
end;
```
