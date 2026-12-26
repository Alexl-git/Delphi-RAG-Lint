---
rule: field-could-be-local
scope: project
---

# field-could-be-local

The field is needed only while one method runs, but it lives as long as the object. A reader has to search the whole class to know that, and two threads disturb each other.

## Wrong

```pascal
type
  TReport = class
  strict private
    FTotal: Integer;
  public
    function Sum(const AValues: array of Integer): Integer;
  end;

function TReport.Sum(const AValues: array of Integer): Integer;
var
  Value: Integer;
begin
  FTotal := 0;
  for Value in AValues do
    FTotal := FTotal + Value;
  Result := FTotal;
end;
```

## Right

```pascal
type
  TReport = class
  public
    function Sum(const AValues: array of Integer): Integer;
  end;

function TReport.Sum(const AValues: array of Integer): Integer;
var
  Value: Integer;
begin
  Result := 0;
  for Value in AValues do
    Result := Result + Value;
end;
```

## Delphi 5

The loop `for .. in` came with Delphi 2005. In older versions count: `for I := 0 to Count - 1`, or `for I := Low(Values) to High(Values)` for an array.
