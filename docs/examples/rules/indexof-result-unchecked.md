---
rule: indexof-result-unchecked
units: System.Classes
---

# indexof-result-unchecked

IndexOf returns -1 when the item is missing. Using it as an index then raises a list error that does not say what was looked for.

## Wrong

```pascal
function ValueAfter(AList: TStrings; const AKey: string): string;
begin
  Result := AList[AList.IndexOf(AKey)];
end;
```

## Right

```pascal
function ValueAfter(AList: TStrings; const AKey: string): string;
var
  I: Integer;
begin
  I := AList.IndexOf(AKey);
  Result := '';
  if I >= 0 then
    Result := AList[I];
end;
```
