---
rule: value-param-assigned
---

# value-param-assigned

A changed parameter no longer holds what the caller passed. A local variable keeps both values clear.

## Wrong

```pascal
function Digits(AValue: Integer): Integer;
begin
  Result := 0;
  while AValue > 0 do
  begin
    AValue := AValue div 10;
    Inc(Result);
  end;
end;
```

## Right

```pascal
function Digits(AValue: Integer): Integer;
var
  Rest: Integer;
begin
  Result := 0;
  Rest := AValue;
  while Rest > 0 do
  begin
    Rest := Rest div 10;
    Inc(Result);
  end;
end;
```
