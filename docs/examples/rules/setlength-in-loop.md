---
rule: setlength-in-loop
---

# setlength-in-loop

Every SetLength by one element may move the whole array. For long arrays the time grows with the square of the length.

## Wrong

```pascal
function Squares(ACount: Integer): TArray<Integer>;
var
  I: Integer;
begin
  Result := nil;
  for I := 1 to ACount do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := I * I;
  end;
end;
```

## Right

```pascal
function Squares(ACount: Integer): TArray<Integer>;
var
  I: Integer;
begin
  SetLength(Result, ACount);
  for I := 1 to ACount do
    Result[I - 1] := I * I;
end;
```

## Delphi 5

Delphi 5 has no TArray<T> (Delphi 2009); declare `TIntegerArray = array of Integer`.
