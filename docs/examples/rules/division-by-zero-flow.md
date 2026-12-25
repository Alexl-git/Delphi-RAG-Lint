---
rule: division-by-zero-flow
units: System.Classes
---

# division-by-zero-flow

With an empty list the counter is still 0 at the division. The program works for years and stops at the first customer without orders.

## Wrong

```pascal
function AverageLength(ALines: TStrings): Integer;
var
  Count, Sum: Integer;
  Line: string;
begin
  Count := 0;
  Sum := 0;
  for Line in ALines do
  begin
    Inc(Sum, Length(Line));
    Count := Count + 1;
  end;
  Result := Sum div Count;
end;
```

## Right

```pascal
function AverageLength(ALines: TStrings): Integer;
var
  Count, Sum: Integer;
  Line: string;
begin
  Result := 0;
  Count := 0;
  Sum := 0;
  for Line in ALines do
  begin
    Inc(Sum, Length(Line));
    Count := Count + 1;
  end;
  if Count > 0 then
    Result := Sum div Count;
end;
```

## Delphi 5

The loop `for .. in` came with Delphi 2005. In older versions count: `for I := 0 to Count - 1`, or `for I := Low(Values) to High(Values)` for an array.
