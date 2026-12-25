---
rule: multiple-loop-jumps
---

# multiple-loop-jumps

Several jumps make it hard to see when a pass ends and when the loop does.

## Wrong

```pascal
procedure Show(const AValues: array of Integer);
var
  Value: Integer;
begin
  for Value in AValues do
  begin
    Write(Value);
    if Value = 0 then
      Continue;
    if Value < 0 then
      Break;
    Writeln;
  end;
end;
```

## Right

```pascal
procedure Show(const AValues: array of Integer);
var
  Value: Integer;
begin
  for Value in AValues do
  begin
    Write(Value);
    if Value < 0 then
      Break;
    if Value <> 0 then
      Writeln;
  end;
end;
```

## Delphi 5

The loop `for .. in` came with Delphi 2005. In older versions count: `for I := 0 to Count - 1`, or `for I := Low(Values) to High(Values)` for an array.
