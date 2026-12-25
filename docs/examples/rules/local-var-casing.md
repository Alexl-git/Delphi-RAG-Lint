---
rule: local-var-casing
---

# local-var-casing

Delphi names are written in PascalCase. A name in lower case reads like a keyword or like code from another language.

## Wrong

```pascal
function Area(AWidth, AHeight: Integer): Integer;
var
  result_value: Integer;
begin
  result_value := AWidth * AHeight;
  Result := result_value;
end;
```

## Right

```pascal
function Area(AWidth, AHeight: Integer): Integer;
var
  ResultValue: Integer;
begin
  ResultValue := AWidth * AHeight;
  Result := ResultValue;
end;
```
