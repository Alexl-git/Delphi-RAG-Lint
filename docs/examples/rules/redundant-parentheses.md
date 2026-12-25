---
rule: redundant-parentheses
---

# redundant-parentheses

Brackets around a single value or a second pair around the same term add nothing and make the reader count them.

## Wrong

```pascal
function Total(APrice, ATax: Currency): Currency;
begin
  Result := ((APrice + ATax));
end;
```

## Right

```pascal
function Total(APrice, ATax: Currency): Currency;
begin
  Result := APrice + ATax;
end;
```
