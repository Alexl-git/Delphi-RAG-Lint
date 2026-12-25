---
rule: large-magic-number
---

# large-magic-number

A large number without a name does not say what it limits or where else it is used.

## Wrong

```pascal
function IsTooBig(ASize: Integer): Boolean;
begin
  Result := ASize > 50000;
end;
```

## Right

```pascal
const
  MAX_ROWS = 50000;

function IsTooBig(ASize: Integer): Boolean;
begin
  Result := ASize > MAX_ROWS;
end;
```
