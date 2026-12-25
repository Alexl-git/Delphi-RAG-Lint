---
rule: method-pascalcase
---

# method-pascalcase

Delphi routine names are written in PascalCase. Another style looks like code from a different library and is harder to search for.

## Wrong

```pascal
function calc_total(ANet, ATax: Integer): Integer;
begin
  Result := ANet + ATax;
end;
```

## Right

```pascal
function CalcTotal(ANet, ATax: Integer): Integer;
begin
  Result := ANet + ATax;
end;
```
