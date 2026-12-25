---
rule: stream-buffer-after-free
units: System.Classes
---

# stream-buffer-after-free

The pointer points into the buffer of the stream. After Free the buffer is gone.

## Wrong

```pascal
procedure ShowFirst;
var
  Stream: TMemoryStream;
  Data: PByte;
begin
  Stream := TMemoryStream.Create;
  try
    Stream.Size := 16;
    Data := Stream.Memory;
  finally
    Stream.Free;
  end;
  Writeln(Data^);
end;
```

## Right

```pascal
procedure ShowFirst;
var
  Stream: TMemoryStream;
  Data: PByte;
begin
  Stream := TMemoryStream.Create;
  try
    Stream.Size := 16;
    Data := Stream.Memory;
    Writeln(Data^);
  finally
    Stream.Free;
  end;
end;
```
