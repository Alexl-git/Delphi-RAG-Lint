---
rule: const-casing
---

# const-casing

Constants look the same everywhere, so a reader knows at once what kind of name he sees.

## Wrong

```pascal
const
  max_rows = 50;

function PageCount(ARows: Integer): Integer;
begin
  Result := (ARows + max_rows - 1) div max_rows;
end;
```

## Right

```pascal
const
  MaxRows = 50;

function PageCount(ARows: Integer): Integer;
begin
  Result := (ARows + MaxRows - 1) div MaxRows;
end;
```
