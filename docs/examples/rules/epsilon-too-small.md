---
rule: epsilon-too-small
units: System.Math
---

# epsilon-too-small

MinDouble is the smallest number there is, not the smallest useful difference. The comparison is as strict as "=", and 0.1 + 0.2 is not 0.3. SameValue chooses a limit that fits the values.

## Wrong

```pascal
function SameWeight(AFirst, ASecond: Double): Boolean;
begin
  Result := Abs(AFirst - ASecond) < MinDouble;
end;
```

## Right

```pascal
function SameWeight(AFirst, ASecond: Double): Boolean;
begin
  Result := SameValue(AFirst, ASecond);
end;
```

## Delphi 5

SameValue came with Delphi 6. Write `Abs(AFirst - ASecond) < 0.000001`, with a limit that fits your values.
