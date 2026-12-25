---
rule: swap-without-temp
---

# swap-without-temp

After the first assignment both variables hold the same value. The old value of the first one is lost.

## Wrong

```pascal
procedure Swap(var AFirst, ASecond: Integer);
begin
  AFirst := ASecond;
  ASecond := AFirst;
end;
```

## Right

```pascal
procedure Swap(var AFirst, ASecond: Integer);
var
  Temp: Integer;
begin
  Temp := AFirst;
  AFirst := ASecond;
  ASecond := Temp;
end;
```
