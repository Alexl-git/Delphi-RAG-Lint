---
rule: random-constant-range
---

# random-constant-range

Random(1) returns a number from 0 up to but not including 1, so it is always 0.

## Wrong

```pascal
function CoinFlip: Boolean;
begin
  Result := Random(1) = 1;
end;
```

## Right

```pascal
function CoinFlip: Boolean;
begin
  Result := Random(2) = 1;
end;
```
