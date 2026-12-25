---
rule: asm-without-win64-variant
also: inline-assembly
---

# asm-without-win64-variant

In 64-bit programs the first parameter arrives in ECX, not in EAX. The code still compiles, and returns nonsense. Plain Pascal works everywhere; if you really need assembler, put it into $IFDEF CPUX86 and keep the Pascal version for the rest.

## Wrong

```pascal
function LowByte(AValue: Cardinal): Cardinal;
asm
  AND EAX, $FF
end;
```

## Right

```pascal
function LowByte(AValue: Cardinal): Cardinal;
begin
  Result := AValue and $FF;
end;
```
