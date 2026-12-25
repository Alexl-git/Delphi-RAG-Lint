---
rule: raw-memory-leak
units: System.Classes
---

# raw-memory-leak

Memory from GetMem belongs to you until FreeMem. Without a finally block it is also lost when the read raises.

## Wrong

```pascal
procedure SkipBytes(Source: TStream; ACount: Integer);
var
  Buffer: Pointer;
begin
  GetMem(Buffer, ACount);
  Source.ReadBuffer(Buffer^, ACount);
end;
```

## Right

```pascal
procedure SkipBytes(Source: TStream; ACount: Integer);
var
  Buffer: Pointer;
begin
  GetMem(Buffer, ACount);
  try
    Source.ReadBuffer(Buffer^, ACount);
  finally
    FreeMem(Buffer);
  end;
end;
```
