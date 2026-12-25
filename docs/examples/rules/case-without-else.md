---
rule: case-without-else
units: System.SysUtils
---

# case-without-else

A new tax code arrives, and the function returns 0 for it without a word. With an else the first test shows it.

## Wrong

```pascal
function TaxPercent(ACode: Char): Integer;
begin
  case ACode of
    'N': Exit(9);
    'R': Exit(5);
  end;
  Result := 0;
end;
```

## Right

```pascal
type
  ETaxError = class(Exception);

function TaxPercent(ACode: Char): Integer;
begin
  case ACode of
    'N': Result := 9;
    'R': Result := 5;
  else
    raise ETaxError.CreateFmt('Unknown tax code %s', [ACode]);
  end;
end;
```
