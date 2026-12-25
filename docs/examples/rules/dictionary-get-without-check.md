---
rule: dictionary-get-without-check
units: System.Classes, System.Generics.Collections
---

# dictionary-get-without-check

A name that is not in the list raises EListError, and "Item not found" does not say which name. TryGetValue asks and reads in one step.

## Wrong

```pascal
function PriceOf(APrices: TDictionary<string, Currency>; const AArticle: string): Currency;
begin
  Result := APrices[AArticle];
end;
```

## Right

```pascal
function PriceOf(APrices: TDictionary<string, Currency>; const AArticle: string): Currency;
begin
  if not APrices.TryGetValue(AArticle, Result) then
    raise EListError.CreateFmt('No price for %s', [AArticle]);
end;
```
