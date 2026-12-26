---
rule: inline-body-after-call
---

# inline-body-after-call

The compiler expands an inline routine only where it has already read the body. Here it makes a normal call in the loop and says nothing about it: the word inline has no effect.

## Wrong

```pascal
unit Squares;

interface

function SumOfSquares(const AValues: array of Double): Double;
function Square(AValue: Double): Double; inline;

implementation

function SumOfSquares(const AValues: array of Double): Double;
var
  Index: Integer;
begin
  Result := 0;
  for Index := 0 to High(AValues) do
    Result := Result + Square(AValues[Index]);
end;

function Square(AValue: Double): Double;
begin
  Result := AValue * AValue;
end;

end.
```

## Right

```pascal
unit Squares;

interface

function SumOfSquares(const AValues: array of Double): Double;
function Square(AValue: Double): Double; inline;

implementation

function Square(AValue: Double): Double;
begin
  Result := AValue * AValue;
end;

function SumOfSquares(const AValues: array of Double): Double;
var
  Index: Integer;
begin
  Result := 0;
  for Index := 0 to High(AValues) do
    Result := Result + Square(AValues[Index]);
end;

end.
```
