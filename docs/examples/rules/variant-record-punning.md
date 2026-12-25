---
rule: variant-record-punning
scope: project
---

# variant-record-punning

Both branches share the same bytes. Reading the other branch gives the bit pattern, not a converted value.

## Wrong

```pascal
type
  TNumber = record
    case Boolean of
      True: (AsInteger: Integer);
      False: (AsSingle: Single);
  end;

function Convert(AValue: Integer): Single;
var
  Number: TNumber;
begin
  Number.AsInteger := AValue;
  Result := Number.AsSingle;
end;
```

## Right

```pascal
function Convert(AValue: Integer): Single;
begin
  Result := AValue;
end;
```
