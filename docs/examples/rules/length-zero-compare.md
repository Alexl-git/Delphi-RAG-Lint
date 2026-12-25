---
rule: length-zero-compare
---

# length-zero-compare

Comparing with the empty string says what is meant. A comparison of the length with zero makes the reader translate it back.

## Wrong

```pascal
function IsBlank(const AName: string): Boolean;
begin
  Result := Length(AName) = 0;
end;
```

## Right

```pascal
function IsBlank(const AName: string): Boolean;
begin
  Result := AName = '';
end;
```
