---
rule: dictionary-get-without-check
units: System.Classes, System.Generics.Collections
---

# dictionary-get-without-check

A name that is not in the list raises EListError, and "Item not found" does not say which name. TryGetValue asks and reads in one step.

## Wrong

```pascal
function LineTotal(APrices: TDictionary<string, Currency>; const AArticle: string; AQuantity: Integer): Currency;
begin
  Result := APrices[AArticle] * AQuantity;
end;
```

## Right

```pascal
function LineTotal(APrices: TDictionary<string, Currency>; const AArticle: string; AQuantity: Integer): Currency;
var
  Price: Currency;
begin
  if not APrices.TryGetValue(AArticle, Price) then
    raise EListError.CreateFmt('No price for %s', [AArticle]);
  Result := Price * AQuantity;
end;
```
