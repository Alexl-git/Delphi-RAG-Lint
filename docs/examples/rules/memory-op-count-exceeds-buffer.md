---
rule: memory-op-count-exceeds-buffer
---

# memory-op-count-exceeds-buffer

The count is larger than the target. The bytes past the end overwrite other variables or the return address.

## Wrong

```pascal
procedure ClearHeader;
var
  Header: array[0..15] of Byte;
begin
  FillChar(Header, 32, 0);
  Writeln(Header[0]);
end;
```

## Right

```pascal
procedure ClearHeader;
var
  Header: array[0..15] of Byte;
begin
  FillChar(Header, SizeOf(Header), 0);
  Writeln(Header[0]);
end;
```
