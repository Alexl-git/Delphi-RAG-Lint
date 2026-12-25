---
rule: consecutive-declaration-section
---

# consecutive-declaration-section

The second var says nothing new. A reader stops and looks for the difference between the two lists.

## Wrong

```pascal
function Average(AFirst, ASecond: Double): Double;
var
  Sum: Double;
var
  Count: Integer;
begin
  Sum := AFirst + ASecond;
  Count := 2;
  Result := Sum / Count;
end;
```

## Right

```pascal
function Average(AFirst, ASecond: Double): Double;
var
  Sum: Double;
  Count: Integer;
begin
  Sum := AFirst + ASecond;
  Count := 2;
  Result := Sum / Count;
end;
```
