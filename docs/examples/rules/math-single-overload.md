---
rule: math-single-overload
units: System.Math
scope: project
---

# math-single-overload

With Single arguments Power computes in Single. The Double result has only about seven correct digits.

## Wrong

```pascal
procedure Growth(ARate, AYears: Single; var AResult: Double);
var
  Rate: Single;
  Years: Single;
begin
  Rate := ARate;
  Years := AYears;
  AResult := Power(Rate, Years);
end;
```

## Right

```pascal
procedure Growth(ARate, AYears: Single; var AResult: Double);
var
  Rate: Single;
  Years: Single;
begin
  Rate := ARate;
  Years := AYears;
  AResult := Power(Double(Rate), Double(Years));
end;
```
