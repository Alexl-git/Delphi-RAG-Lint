---
rule: effect-free-in-loop-invariant
units: System.Classes
scope: project
---

# effect-free-in-loop-invariant

The limit is the same for every line, but the program calculates it again and again. Ask once before the loop.

## Wrong

```pascal
function LimitFor(ALevel: Integer): Integer;
var
  I: Integer;
begin
  Result := 1;
  for I := 1 to ALevel do
    Result := Result * 2;
end;

function CountLong(const ALengths: array of Integer; ALevel: Integer): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := Low(ALengths) to High(ALengths) do
    if ALengths[I] > LimitFor(ALevel) then
      Inc(Result);
end;
```

## Right

```pascal
function LimitFor(ALevel: Integer): Integer;
var
  I: Integer;
begin
  Result := 1;
  for I := 1 to ALevel do
    Result := Result * 2;
end;

function CountLong(const ALengths: array of Integer; ALevel: Integer): Integer;
var
  Item, Limit: Integer;
begin
  Result := 0;
  Limit := LimitFor(ALevel);
  for Item in ALengths do
    if Item > Limit then
      Inc(Result);
end;
```

## Delphi 5

The loop `for .. in` came with Delphi 2005. In older versions count: `for I := 0 to Count - 1`, or `for I := Low(Values) to High(Values)` for an array.
