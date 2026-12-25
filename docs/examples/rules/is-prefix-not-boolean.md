---
rule: is-prefix-not-boolean
---

# is-prefix-not-boolean

A name starting with Is asks a yes or no question. A caller does not expect a number.

## Wrong

```pascal
function IsOpen(AHandle: Integer): Integer;
begin
  Result := AHandle;
end;
```

## Right

```pascal
function IsOpen(AHandle: Integer): Boolean;
begin
  Result := AHandle <> 0;
end;
```
