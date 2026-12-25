---
rule: identifier-case-mismatch
---

# identifier-case-mismatch

Delphi ignores case, readers and searches do not. A name spelled two ways looks like two names.

## Wrong

```pascal
function Double(AValue: Integer): Integer;
var
  Total: Integer;
begin
  total := AValue * 2;
  Result := total;
end;
```

## Right

```pascal
function Double(AValue: Integer): Integer;
var
  Total: Integer;
begin
  Total := AValue * 2;
  Result := Total;
end;
```
