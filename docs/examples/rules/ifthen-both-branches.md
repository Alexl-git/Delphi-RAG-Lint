---
rule: ifthen-both-branches
units: System.Math
---

# ifthen-both-branches

IfThen is a function, so both values are computed before it chooses. With an empty array the division runs anyway and raises.

## Wrong

```pascal
function Share(ATotal, ACount: Integer): Integer;
begin
  Result := IfThen(ACount = 0, 0, ATotal div ACount);
end;
```

## Right

```pascal
function Share(ATotal, ACount: Integer): Integer;
begin
  Result := 0;
  if ACount <> 0 then
    Result := ATotal div ACount;
end;
```
