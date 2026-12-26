---
rule: alloc-size-from-data
units: System.Classes
---

# alloc-size-from-data

The number comes from the file. A damaged or hostile file can say two billion, and the program asks for that much memory before it reads a single byte of the data.

## Wrong

```pascal
function ReadBlock(ASource: TStream): TArray<Byte>;
var
  Size: Integer;
begin
  ASource.ReadBuffer(Size, SizeOf(Size));
  SetLength(Result, Size);
  ASource.ReadBuffer(Result, Size);
end;
```

## Right

```pascal
const
  MaxBlockSize = 1_000_000;

function ReadBlock(ASource: TStream): TArray<Byte>;
var
  Size: Integer;
begin
  ASource.ReadBuffer(Size, SizeOf(Size));
  if (Size < 0) or (Size > MaxBlockSize) then
    raise EReadError.CreateFmt('Damaged file: a block of %d bytes', [Size]);
  SetLength(Result, Size);
  ASource.ReadBuffer(Result, Size);
end;
```

## Delphi 5

TArray came with Delphi 2009. In older versions declare the type: `type TValues = array of Integer`, with the element type that you need.
