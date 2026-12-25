---
rule: constant-index-out-of-range
wrong-no-compile: newer compilers refuse a constant index outside the array
---

# constant-index-out-of-range

The array ends at 6. The program reads the memory behind it: another variable, or an access violation.

## Wrong

```pascal
type
  TWeekHours = array[0..6] of Integer;

function LastDay(const AHours: TWeekHours): Integer;
begin
  Result := AHours[7];
end;
```

## Right

```pascal
type
  TWeekHours = array[0..6] of Integer;

function LastDay(const AHours: TWeekHours): Integer;
begin
  Result := AHours[High(AHours)];
end;
```
