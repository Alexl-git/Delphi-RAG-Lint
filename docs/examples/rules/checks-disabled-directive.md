---
rule: checks-disabled-directive
also: undocumented-check-suppression
---

# checks-disabled-directive

The switch stays off until the end of the unit. The checksum needs that, but all code below it loses its overflow check too, and nobody notices. Calculate with a larger type and cut off on purpose.

## Wrong

```pascal
{$Q-}
function Checksum(const AData: array of Byte): Cardinal;
const
  Factor = 31;
var
  Item: Byte;
begin
  Result := 0;
  for Item in AData do
    Result := Result * Factor + Item;
end;
```

## Right

```pascal
function Checksum(const AData: array of Byte): Cardinal;
const
  Factor = 31;
var
  Item: Byte;
begin
  Result := 0;
  for Item in AData do
    Result := (UInt64(Result) * Factor + Item) and High(Cardinal);
end;
```

## Delphi 5

The loop `for .. in` came with Delphi 2005. In older versions count: `for I := 0 to Count - 1`, or `for I := Low(Values) to High(Values)` for an array.
