---
rule: epsilon-compare-without-abs
---

# epsilon-compare-without-abs

When the weight is far below the target, the difference is a large negative number, and that is below every limit. -1000 counts as equal to 5.

## Wrong

```pascal
function SameWeight(AWeight, ATarget: Double): Boolean;
const
  Epsilon = 0.001;
begin
  Result := AWeight - ATarget < Epsilon;
end;
```

## Right

```pascal
function SameWeight(AWeight, ATarget: Double): Boolean;
const
  Epsilon = 0.001;
begin
  Result := Abs(AWeight - ATarget) < Epsilon;
end;
```
