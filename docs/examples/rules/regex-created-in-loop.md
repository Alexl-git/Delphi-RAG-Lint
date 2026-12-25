---
rule: regex-created-in-loop
units: System.RegularExpressions
---

# regex-created-in-loop

The pattern is compiled again on every pass. On a long list most of the time goes into compiling, not into matching.

## Wrong

```pascal
function CountNumbers(const ALines: array of string): Integer;
var
  Line: string;
begin
  Result := 0;
  for Line in ALines do
    if TRegEx.IsMatch(Line, '^\d+$') then
      Inc(Result);
end;
```

## Right

```pascal
function CountNumbers(const ALines: array of string): Integer;
var
  Line: string;
  Number: TRegEx;
begin
  Result := 0;
  Number := TRegEx.Create('^\d+$');
  for Line in ALines do
    if Number.IsMatch(Line) then
      Inc(Result);
end;
```

## Delphi 5

Delphi 5 has no TRegEx (Delphi XE brought it); with a library such as TRegExpr the same applies.
