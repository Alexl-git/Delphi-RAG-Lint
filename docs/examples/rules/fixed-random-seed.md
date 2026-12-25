---
rule: fixed-random-seed
---

# fixed-random-seed

A constant seed gives the same sequence in every run. Whoever knows one run knows the codes of all others.

## Wrong

```pascal
procedure PrepareCodes;
begin
  RandSeed := 1;
end;
```

## Right

```pascal
procedure PrepareCodes;
begin
  Randomize;
end;
```
