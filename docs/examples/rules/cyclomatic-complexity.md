---
rule: cyclomatic-complexity
config: {"thresholds": {"cyclomatic-complexity": 6}}
---

# cyclomatic-complexity

Every if is one more path that needs a test. The example shows a small one; from thirty paths on nobody tests them all. A table has one path. A case or an if / else if chain whose arms hold one statement each counts once (2.18); the separate ifs below count one by one.

## Wrong

```pascal
type
  TWeekDay = 1..7;

function DayName(ADay: TWeekDay): string;
begin
  Result := '';
  if ADay = 1 then
    Result := 'Monday';
  if ADay = 2 then
    Result := 'Tuesday';
  if ADay = 3 then
    Result := 'Wednesday';
  if ADay = 4 then
    Result := 'Thursday';
  if ADay = 5 then
    Result := 'Friday';
  if ADay = 6 then
    Result := 'Saturday';
  if ADay = 7 then
    Result := 'Sunday';
end;
```

## Right

```pascal
type
  TWeekDay = 1..7;

function DayName(ADay: TWeekDay): string;
const
  Names: array[TWeekDay] of string = ('Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday');
begin
  Result := Names[ADay];
end;
```
