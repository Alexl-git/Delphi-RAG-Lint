---
rule: decompress-without-limit
units: System.SysUtils, System.Classes, System.ZLib
---

# decompress-without-limit

A few kilobytes of compressed zeros become gigabytes, and the server has no memory left. Read in blocks and stop at a limit.

## Wrong

```pascal
procedure Expand(ASource, ATarget: TStream);
var
  Reader: TZDecompressionStream;
begin
  Reader := TZDecompressionStream.Create(ASource);
  try
    ATarget.CopyFrom(Reader, 0);
  finally
    Reader.Free;
  end;
end;
```

## Right

```pascal
procedure Expand(ASource, ATarget: TStream);
const
  MaxSize = 50_000_000;
var
  Reader: TZDecompressionStream;
  Block: TBytes;
  Count: Integer;
begin
  SetLength(Block, $FFFF);
  Reader := TZDecompressionStream.Create(ASource);
  try
    repeat
      Count := Reader.Read(Block, Length(Block));
      if ATarget.Size + Count > MaxSize then
        raise EReadError.Create('The data is too large');
      ATarget.WriteBuffer(Block, Count);
    until Count = 0;
  finally
    Reader.Free;
  end;
end;
```
