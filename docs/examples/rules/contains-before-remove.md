---
rule: contains-before-remove
units: System.Generics.Collections
---

# contains-before-remove

Remove does nothing when the key is missing, so the question is not needed. It only searches the dictionary twice.

## Wrong

```pascal
procedure Forget(APrices: TDictionary<string, Integer>; const AArticle: string);
begin
  if APrices.ContainsKey(AArticle) then
    APrices.Remove(AArticle);
end;
```

## Right

```pascal
procedure Forget(APrices: TDictionary<string, Integer>; const AArticle: string);
begin
  APrices.Remove(AArticle);
end;
```
