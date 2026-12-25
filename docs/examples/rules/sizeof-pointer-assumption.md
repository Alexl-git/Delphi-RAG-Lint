---
rule: sizeof-pointer-assumption
---

# sizeof-pointer-assumption

A pointer has 4 bytes in Win32 and 8 in Win64. A check against one number breaks in the other build.

## Wrong

```pascal
function IsSupported: Boolean;
begin
  Result := SizeOf(Pointer) = 4;
end;
```

## Right

```pascal
function IsSupported: Boolean;
begin
  Result := SizeOf(Pointer) = SizeOf(NativeInt);
end;
```
