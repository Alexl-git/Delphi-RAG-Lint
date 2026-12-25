---
rule: math-argument-out-of-domain
---

# math-argument-out-of-domain

The function is not defined for this value, so the call raises an invalid operation at run time.

## Wrong

```pascal
function Scale: Double;
begin
  Result := Ln(0);
end;
```

## Right

```pascal
function Scale: Double;
begin
  Result := Ln(1);
end;
```
