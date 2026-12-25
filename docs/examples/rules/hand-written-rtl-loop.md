---
rule: hand-written-rtl-loop
scope: project
also: concat-in-loop
---

# hand-written-rtl-loop

A loop that builds a repeated character has to be read to be understood. StringOfChar says it in one call.

## Wrong

```pascal
function Rule(AWidth: Integer): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to AWidth do
    Result := Result + '-';
end;
```

## Right

```pascal
function Rule(AWidth: Integer): string;
begin
  Result := StringOfChar('-', AWidth);
end;
```
