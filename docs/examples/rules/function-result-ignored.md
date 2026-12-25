---
rule: function-result-ignored
---

# function-result-ignored

The function only computes a value. Calling it without using the value does nothing, and the reader expects an effect.

## Wrong

```pascal
function NextNumber(ANumber: Integer): Integer;
begin
  Result := ANumber + 1;
end;

procedure Advance(var ANumber: Integer);
begin
  NextNumber(ANumber);
end;
```

## Right

```pascal
function NextNumber(ANumber: Integer): Integer;
begin
  Result := ANumber + 1;
end;

procedure Advance(var ANumber: Integer);
begin
  ANumber := NextNumber(ANumber);
end;
```
