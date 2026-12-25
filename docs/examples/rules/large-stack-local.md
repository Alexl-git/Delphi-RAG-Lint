---
rule: large-stack-local
also: unreadable-literal
---

# large-stack-local

A thread stack is small, 1 MB by default. A large local array overflows it, at once or only when the routine is called deeper.

## Wrong

```pascal
function Checksum: Integer;
var
  Buffer: array[0..2000000] of Byte;
  Value: Byte;
begin
  FillChar(Buffer, SizeOf(Buffer), 0);
  Result := 0;
  for Value in Buffer do
    Inc(Result, Value);
end;
```

## Right

```pascal
const
  BUFFER_SIZE = 2_000_000;

function Checksum: Integer;
var
  Buffer: TArray<Byte>;
  Value: Byte;
begin
  SetLength(Buffer, BUFFER_SIZE);
  Result := 0;
  for Value in Buffer do
    Inc(Result, Value);
end;
```

## Delphi 5

Delphi 5 has no for..in and no TArray; declare a named dynamic array type and use an index loop.
