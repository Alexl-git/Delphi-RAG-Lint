---
rule: address-of-local-returned
units: System.Types
---

# address-of-local-returned

The local variable is gone when the function returns; the next call uses its place on the stack. The caller reads a point that changes by itself.

## Wrong

```pascal
function CenterOf(const ARect: TRect): PPoint;
var
  Center: TPoint;
begin
  Center := ARect.CenterPoint;
  Result := @Center;
end;
```

## Right

```pascal
function CenterOf(const ARect: TRect): TPoint;
begin
  Result := ARect.CenterPoint;
end;
```
