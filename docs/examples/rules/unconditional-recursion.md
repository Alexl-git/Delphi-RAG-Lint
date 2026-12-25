---
rule: unconditional-recursion
---

# unconditional-recursion

The routine calls itself on every path, so it never returns and ends with a stack overflow.

## Wrong

```pascal
function Factorial(AValue: Integer): Int64;
begin
  Result := AValue * Factorial(AValue - 1);
end;
```

## Right

```pascal
function Factorial(AValue: Integer): Int64;
begin
  Result := 1;
  if AValue > 1 then
    Result := AValue * Factorial(AValue - 1);
end;
```
