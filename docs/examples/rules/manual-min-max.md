---
rule: manual-min-max
units: System.Math
---

# manual-min-max

The reader has to follow a test and an assignment to see that this is the smaller of two values. Min says it, and nobody can turn the operator around by mistake.

## Wrong

```pascal
procedure LimitRows(var ARowCount: Integer; APageSize: Integer);
begin
  if ARowCount > APageSize then
    ARowCount := APageSize;
end;
```

## Right

```pascal
procedure LimitRows(var ARowCount: Integer; APageSize: Integer);
begin
  ARowCount := Min(ARowCount, APageSize);
end;
```
