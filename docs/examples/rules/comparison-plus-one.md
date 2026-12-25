---
rule: comparison-plus-one
---

# comparison-plus-one

"At least one more than the limit" is a long way to say "more than the limit". At the largest number the addition even overflows.

## Wrong

```pascal
function IsOverLimit(ACount, ALimit: Integer): Boolean;
begin
  Result := ACount >= ALimit + 1;
end;
```

## Right

```pascal
function IsOverLimit(ACount, ALimit: Integer): Boolean;
begin
  Result := ACount > ALimit;
end;
```
