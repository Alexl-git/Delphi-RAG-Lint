---
rule: assignment-narrows
scope: project
---

# assignment-narrows

An Integer ends at 2 GB. A larger size is cut off without an error and may even become negative.

## Wrong

```pascal
function BlocksFor(AFileSize: Int64): Int64;
const
  BlockSize = 512;
var
  Size: Integer;
begin
  Size := AFileSize;
  Result := (Size + BlockSize - 1) div BlockSize;
end;
```

## Right

```pascal
function BlocksFor(AFileSize: Int64): Int64;
const
  BlockSize = 512;
var
  Size: Int64;
begin
  Size := AFileSize;
  Result := (Size + BlockSize - 1) div BlockSize;
end;
```
