---
rule: param-name-prefix
---

# param-name-prefix

Without a prefix a parameter looks like a local variable or a field, and inside a method a property of the same name is easily hidden.

## Wrong

```pascal
function Total(net, tax: Integer): Integer;
begin
  Result := net + tax;
end;
```

## Right

```pascal
function Total(ANet, ATax: Integer): Integer;
begin
  Result := ANet + ATax;
end;
```
