---
rule: variant-in-loop
---

# variant-in-loop

Every operation on a Variant finds out the type at run time. In a loop that costs much more than the arithmetic itself.

## Wrong

```pascal
function SumUp(ACount: Integer): Integer;
var
  Total: Variant;
  I: Integer;
begin
  Total := 0;
  for I := 1 to ACount do
    Total := Total + I;
  Result := Total;
end;
```

## Right

```pascal
function SumUp(ACount: Integer): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to ACount do
    Inc(Result, I);
end;
```
