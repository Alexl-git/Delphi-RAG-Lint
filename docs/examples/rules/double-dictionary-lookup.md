---
rule: double-dictionary-lookup
units: System.Generics.Collections
---

# double-dictionary-lookup

The dictionary is searched twice for the same key. In a loop over many rows that is half of the time. TryGetValue asks and reads in one step.

## Wrong

```pascal
function PriceOf(APrices: TDictionary<string, Integer>; const AArticle: string): Integer;
begin
  Result := 0;
  if APrices.ContainsKey(AArticle) then
    Result := APrices[AArticle];
end;
```

## Right

```pascal
function PriceOf(APrices: TDictionary<string, Integer>; const AArticle: string): Integer;
begin
  if not APrices.TryGetValue(AArticle, Result) then
    Result := 0;
end;
```
