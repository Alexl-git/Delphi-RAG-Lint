---
rule: syntax-error
wrong-no-compile: the source does not parse
---

# syntax-error

The unit does not parse. Nothing after the error can be trusted, neither by the compiler nor by the linter.

## Wrong

```pascal
function Twice(AValue: Integer): Integer;
begin
  Result := (AValue * 2;
end;
```

## Right

```pascal
function Twice(AValue: Integer): Integer;
begin
  Result := AValue * 2;
end;
```
