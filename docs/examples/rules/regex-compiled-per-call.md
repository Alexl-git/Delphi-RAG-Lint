---
rule: regex-compiled-per-call
scope: project
library: yes
units: System.RegularExpressions
---

# regex-compiled-per-call

The loop looks harmless, because the pattern stands in the routine it calls. It is compiled again for every line, and that takes longer than the match. Create the expression once and hand it over.

## Wrong

```pascal
function IsNumber(const AText: string): Boolean;
begin
  Result := TRegEx.IsMatch(AText, '^\d+$');
end;

function CountNumbers(const ALines: array of string): Integer;
var
  Line: string;
begin
  Result := 0;
  for Line in ALines do
    if IsNumber(Line) then
      Inc(Result);
end;
```

## Right

```pascal
function IsNumber(const ANumber: TRegEx; const AText: string): Boolean;
begin
  Result := ANumber.IsMatch(AText);
end;

function CountNumbers(const ALines: array of string): Integer;
var
  Line: string;
  Number: TRegEx;
begin
  Result := 0;
  Number := TRegEx.Create('^\d+$');
  for Line in ALines do
    if IsNumber(Number, Line) then
      Inc(Result);
end;
```

## Delphi 5

Delphi 5 has no TRegEx (Delphi XE brought it); with a library such as TRegExpr the same applies.
