---
rule: local-used-only-in-nested-routine
---

# local-used-only-in-nested-routine

Row belongs to AddTo, but it stands among the variables of Total. Everybody who changes Total has to read AddTo to learn that no value goes from one to the other.

## Wrong

```pascal
function Total(const AValues: array of Integer): Integer;
var
  Sum: Integer;
  Row: Integer;
  Index: Integer;

  procedure AddTo(AValue: Integer);
  begin
    Row := AValue * 2;
    Sum := Sum + Row;
  end;

begin
  Sum := 0;
  for Index := 0 to High(AValues) do
    AddTo(AValues[Index]);
  Result := Sum;
end;
```

## Right

```pascal
function Total(const AValues: array of Integer): Integer;
var
  Sum: Integer;
  Index: Integer;

  procedure AddTo(AValue: Integer);
  var
    Row: Integer;
  begin
    Row := AValue * 2;
    Sum := Sum + Row;
  end;

begin
  Sum := 0;
  for Index := 0 to High(AValues) do
    AddTo(AValues[Index]);
  Result := Sum;
end;
```
