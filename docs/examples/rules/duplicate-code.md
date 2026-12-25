---
rule: duplicate-code
scope: project
config: {"thresholds": {"duplicate-code": 40}}
---

# duplicate-code

An error in the calculation is corrected in one place and stays in the other. The example shows a small copy; the rule reports only longer ones. One routine with a parameter does both.

## Wrong

```pascal
procedure PrintStock(ACount, ASize: Integer);
var
  Boxes, Rest: Integer;
begin
  Boxes := ACount div ASize;
  Rest := ACount mod ASize;
  if Rest > 0 then
    Boxes := Boxes + 1;
  Writeln('Boxes: ', Boxes);
  Writeln('Last box: ', Rest);
end;

procedure PrintOrder(ACount, ASize: Integer);
var
  Boxes, Rest: Integer;
begin
  Boxes := ACount div ASize;
  Rest := ACount mod ASize;
  if Rest > 0 then
    Boxes := Boxes + 1;
  Writeln('Boxes: ', Boxes);
  Writeln('Last box: ', Rest);
end;
```

## Right

```pascal
procedure PrintBoxes(ACount, ASize: Integer);
var
  Boxes, Rest: Integer;
begin
  Boxes := ACount div ASize;
  Rest := ACount mod ASize;
  if Rest > 0 then
    Boxes := Boxes + 1;
  Writeln('Boxes: ', Boxes);
  Writeln('Last box: ', Rest);
end;
```
