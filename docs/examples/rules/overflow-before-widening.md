---
rule: overflow-before-widening
---

# overflow-before-widening

Both operands are Integer, so the product is computed in 32 bits and wraps before it reaches the Int64.

## Wrong

```pascal
function ImageBytes(AWidth, AHeight: Integer): Int64;
var
  W, H: Integer;
  Size: Int64;
begin
  W := AWidth;
  H := AHeight;
  Size := W * H;
  Result := Size;
end;
```

## Right

```pascal
function ImageBytes(AWidth, AHeight: Integer): Int64;
var
  W, H: Integer;
  Size: Int64;
begin
  W := AWidth;
  H := AHeight;
  Size := Int64(W) * H;
  Result := Size;
end;
```
