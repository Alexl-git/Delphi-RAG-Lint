---
rule: win64-pointer-cast
---

# win64-pointer-cast

A pointer has 8 bytes in Win64. An Integer keeps only half of it, and the address is wrong later.

## Wrong

```pascal
function Key(AObject: TObject): Integer;
begin
  Result := Integer(AObject);
end;
```

## Right

```pascal
function Key(AObject: TObject): NativeInt;
begin
  Result := NativeInt(AObject);
end;
```

## Delphi 5

Delphi 5 is 32-bit only and has no NativeInt (Delphi 2007, usable from 2009); declare your own type for pointer-sized integers.
