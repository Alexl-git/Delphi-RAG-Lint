---
rule: inline-assembly
also: asm-without-win64-variant
---

# inline-assembly

Assembler code runs on one processor only and has to be written again for Win64 and other targets.

## Wrong

```pascal
function Twice(AValue: Integer): Integer;
asm
  add eax, eax
end;
```

## Right

```pascal
function Twice(AValue: Integer): Integer;
begin
  Result := AValue * 2;
end;
```
