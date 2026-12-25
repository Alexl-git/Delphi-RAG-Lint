---
rule: pascal-style-result
---

# pascal-style-result

Assigning to the function name is the old form. It looks like a recursive call and cannot be read back.

## Wrong

```pascal
function Twice(AValue: Integer): Integer;
begin
  Twice := AValue * 2;
end;
```

## Right

```pascal
function Twice(AValue: Integer): Integer;
begin
  Result := AValue * 2;
end;
```

## Delphi 5

Result exists since Delphi 1.
