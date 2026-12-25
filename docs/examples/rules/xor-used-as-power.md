---
rule: xor-used-as-power
---

# xor-used-as-power

In Delphi xor is a bit operation, not a power. 2 xor 8 is 10, not 256.

## Wrong

```pascal
function BufferSize: Integer;
begin
  Result := 2 xor 8;
end;
```

## Right

```pascal
function BufferSize: Integer;
begin
  Result := 1 shl 8;
end;
```
