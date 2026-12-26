---
rule: cognitive-complexity
units: System.Classes
config: {"thresholds": {"cognitive-complexity": 5}}
---

# cognitive-complexity

Each level of nesting is one more thing to keep in mind. The code below is short, but the third level already needs a second look; real routines go on like this for a page. Leave early, and the main path stays at the left edge.

## Wrong

```pascal
procedure PrintLongNames(ANames: TStrings);
const
  Limit = 20;
var
  Name: string;
begin
  if ANames <> nil then
    for Name in ANames do
      if Name <> '' then
      begin
        if Length(Name) > Limit then
          Writeln(Name)
        else
          Writeln('.');
      end;
end;
```

## Right

```pascal
procedure PrintName(const AName: string);
const
  Limit = 20;
begin
  if Length(AName) > Limit then
    Writeln(AName)
  else
    Writeln('.');
end;

procedure PrintLongNames(ANames: TStrings);
var
  Name: string;
begin
  if ANames = nil then
    Exit;
  for Name in ANames do
    if Name <> '' then
      PrintName(Name);
end;
```

## Delphi 5

The loop `for .. in` came with Delphi 2005. In older versions count: `for I := 0 to Count - 1`, or `for I := Low(Values) to High(Values)` for an array.
