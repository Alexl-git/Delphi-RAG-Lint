---
rule: result-record-field-not-set
scope: project
---

# result-record-field-not-set

The compiler warns when a function sets no field at all; one field is enough to silence it. The others keep what was on the stack: for an empty list the caller gets a number that changes from run to run.

## Wrong

```pascal
type
  TAverage = record
    IsKnown: Boolean;
    Value: Double;
  end;

function AverageOf(const AValues: array of Double): TAverage;
var
  Total: Double;
  I: Integer;
begin
  Total := 0;
  for I := Low(AValues) to High(AValues) do
    Total := Total + AValues[I];
  Result.IsKnown := Length(AValues) > 0;
  if Result.IsKnown then
    Result.Value := Total / Length(AValues);
end;

function LimitOf(const AValues: array of Double): Double;
begin
  Result := AverageOf(AValues).Value * 1.5;
end;
```

## Right

```pascal
type
  TAverage = record
    IsKnown: Boolean;
    Value: Double;
  end;

function AverageOf(const AValues: array of Double): TAverage;
var
  Total: Double;
  I: Integer;
begin
  Total := 0;
  for I := Low(AValues) to High(AValues) do
    Total := Total + AValues[I];
  Result.IsKnown := Length(AValues) > 0;
  Result.Value := 0;
  if Result.IsKnown then
    Result.Value := Total / Length(AValues);
end;

function LimitOf(const AValues: array of Double): Double;
begin
  Result := AverageOf(AValues).Value * 1.5;
end;
```
