---
rule: goto-statement
---

# goto-statement

A jump leaves the reader to search for the label and to work out which statements were skipped. Loops and Exit say the same directly.

## Wrong

```pascal
function FirstNegative(const AValues: array of Integer): Integer;
label
  Found;
var
  I: Integer;
begin
  for I := 0 to High(AValues) do
    if AValues[I] < 0 then
      goto Found;
  Exit(-1);
Found:
  Result := I;
end;
```

## Right

```pascal
function FirstNegative(const AValues: array of Integer): Integer;
var
  I: Integer;
begin
  for I := 0 to High(AValues) do
    if AValues[I] < 0 then
      Exit(I);
  Result := -1;
end;
```

## Delphi 5

Exit with a value came with Delphi 2009. In older versions write `Result := ...; Exit;`.
