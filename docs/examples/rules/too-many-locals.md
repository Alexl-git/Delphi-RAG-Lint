---
rule: too-many-locals
---

# too-many-locals

A routine with dozens of local variables does many things at once. Grouping them into a record or splitting the routine makes each part readable.

## Wrong

```pascal
procedure PrintTotals;
var
  Q01, Q02, Q03, Q04, Q05, Q06, Q07, Q08, Q09, Q10, Q11, Q12, Q13: Integer;
  P01, P02, P03, P04, P05, P06, P07, P08, P09, P10, P11, P12, P13: Integer;
begin
  Q01 := 1; Q02 := 2; Q03 := 3; Q04 := 4; Q05 := 5; Q06 := 6; Q07 := 7;
  Q08 := 8; Q09 := 9; Q10 := 10; Q11 := 11; Q12 := 12; Q13 := 13;
  P01 := Q01; P02 := Q02; P03 := Q03; P04 := Q04; P05 := Q05; P06 := Q06; P07 := Q07;
  P08 := Q08; P09 := Q09; P10 := Q10; P11 := Q11; P12 := Q12; P13 := Q13;
  Writeln(P01 + P02 + P03 + P04 + P05 + P06 + P07 + P08 + P09 + P10 + P11 + P12 + P13);
end;
```

## Right

```pascal
type
  TMonthValues = array[1..13] of Integer;

procedure PrintTotals;
var
  Quantities: TMonthValues;
  I, Total: Integer;
begin
  Total := 0;
  for I := Low(Quantities) to High(Quantities) do
  begin
    Quantities[I] := I;
    Inc(Total, Quantities[I]);
  end;
  Writeln(Total);
end;
```
