---
rule: wrong-size-memory-op
units: System.SysUtils
---

# wrong-size-memory-op

SizeOf of a pointer gives 4 or 8 bytes, not the size of what it points to.

## Wrong

```pascal
type
  THeader = record
    Kind, Size: Integer;
  end;

procedure Clear(AHeader: PByte);
var
  Header: ^THeader;
begin
  Header := Pointer(AHeader);
  FillChar(Header^, SizeOf(Header), 0);
end;
```

## Right

```pascal
type
  THeader = record
    Kind, Size: Integer;
  end;

procedure Clear(AHeader: PByte);
var
  Header: ^THeader;
begin
  Header := Pointer(AHeader);
  FillChar(Header^, SizeOf(Header^), 0);
end;
```
