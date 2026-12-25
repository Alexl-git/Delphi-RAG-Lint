---
rule: comparison-same-operands
units: System.Types
---

# comparison-same-operands

A value is always equal to itself, so this part tests nothing. It should have been the other point; copy and paste.

## Wrong

```pascal
function SamePlace(const AFirst, ASecond: TPoint): Boolean;
begin
  Result := (AFirst.X = ASecond.X) and (AFirst.Y = AFirst.Y);
end;
```

## Right

```pascal
function SamePlace(const AFirst, ASecond: TPoint): Boolean;
begin
  Result := (AFirst.X = ASecond.X) and (AFirst.Y = ASecond.Y);
end;
```
