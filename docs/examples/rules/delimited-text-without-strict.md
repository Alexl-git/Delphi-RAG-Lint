---
rule: delimited-text-without-strict
units: System.Classes
---

# delimited-text-without-strict

"New York;Rome" becomes three towns, because without StrictDelimiter every blank separates too.

## Wrong

```pascal
procedure ReadTowns(ATowns: TStrings; const ALine: string);
begin
  ATowns.Delimiter := ';';
  ATowns.DelimitedText := ALine;
end;
```

## Right

```pascal
procedure ReadTowns(ATowns: TStrings; const ALine: string);
begin
  ATowns.Delimiter := ';';
  ATowns.StrictDelimiter := True;
  ATowns.DelimitedText := ALine;
end;
```

## Delphi 5

StrictDelimiter came with Delphi 2006. In older versions search the separator with Pos and cut the parts with Copy.
