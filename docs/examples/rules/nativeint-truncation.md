---
rule: nativeint-truncation
---

# nativeint-truncation

On Win64 a NativeInt has 64 bits. The cast keeps 32 of them, and a large size or address comes out wrong.

## Wrong

```pascal
function BlockLength(ASize: NativeInt): Integer;
begin
  Result := Integer(ASize);
end;
```

## Right

```pascal
function BlockLength(ASize: NativeInt): NativeInt;
begin
  Result := ASize;
end;
```

## Delphi 5

Delphi 5 is 32-bit only and has no NativeInt; keep such casts in one place for a later port.
