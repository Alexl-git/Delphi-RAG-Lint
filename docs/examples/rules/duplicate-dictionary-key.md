---
rule: duplicate-dictionary-key
units: System.Generics.Collections
---

# duplicate-dictionary-key

The second Add raises EListError at the start of the program. With AddOrSetValue it would be worse: the first value would be lost without a word.

## Wrong

```pascal
procedure FillMonths(AMonths: TDictionary<string, Integer>);
begin
  AMonths.Add('jan', 1);
  AMonths.Add('feb', 2);
  AMonths.Add('jan', 3);
end;
```

## Right

```pascal
procedure FillMonths(AMonths: TDictionary<string, Integer>);
begin
  AMonths.Add('jan', 1);
  AMonths.Add('feb', 2);
  AMonths.Add('mar', 3);
end;
```
