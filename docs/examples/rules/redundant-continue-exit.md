---
rule: redundant-continue-exit
---

# redundant-continue-exit

Continue as the last statement of a loop, or Exit as the last one of a routine, changes nothing. The reader looks for code that it skips.

## Wrong

```pascal
procedure AddPositive(const AValues: array of Integer; var ATotal: Integer);
var
  Value: Integer;
begin
  for Value in AValues do
  begin
    if Value > 0 then
      Inc(ATotal, Value);
    Continue;
  end;
end;
```

## Right

```pascal
procedure AddPositive(const AValues: array of Integer; var ATotal: Integer);
var
  Value: Integer;
begin
  for Value in AValues do
    if Value > 0 then
      Inc(ATotal, Value);
end;
```

## Delphi 5

Delphi 5 has no `for..in` (Delphi 2005 brought it); use a loop from Low to High.
