---
rule: raw-record-write
units: System.Classes
---

# raw-record-write

A record written as raw bytes carries its alignment holes, which hold whatever was in memory. A string or other pointer field writes an address that is worthless to the reader.

## Wrong

```pascal
type
  THeader = record
    Kind: Byte;
    Size: Integer;
  end;

procedure SaveHeader(AStream: TStream; const AHeader: THeader);
begin
  AStream.WriteBuffer(AHeader, SizeOf(AHeader));
end;
```

## Right

```pascal
type
  THeader = record
    Kind: Byte;
    Size: Integer;
  end;

procedure SaveHeader(AStream: TStream; const AHeader: THeader);
begin
  AStream.WriteBuffer(AHeader.Kind, SizeOf(AHeader.Kind));
  AStream.WriteBuffer(AHeader.Size, SizeOf(AHeader.Size));
end;
```
