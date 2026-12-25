---
rule: index-possibly-out-of-range
---

# index-possibly-out-of-range

Nothing shows that the index lies inside the array. A wrong value from a caller reads other memory or raises.

## Wrong

```pascal
function DayName(ADay: Integer): string;
const
  NAMES: array[0..2] of string = ('Mon', 'Tue', 'Wed');
begin
  Result := NAMES[ADay];
end;
```

## Right

```pascal
function DayName(ADay: Integer): string;
const
  NAMES: array[0..2] of string = ('Mon', 'Tue', 'Wed');
begin
  if ADay < Low(NAMES) then
    Exit('');
  if ADay > High(NAMES) then
    Exit('');
  Result := NAMES[ADay];
end;
```

## Delphi 5

Exit with a value came with Delphi 2009. In older versions write `Result := ...; Exit;`.
