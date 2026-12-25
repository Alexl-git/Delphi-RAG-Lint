---
rule: const-group-enum
---

# const-group-enum

A level can hold 17 here, and the compiler does not mind. An enumeration allows only the values that exist, and a case statement can be checked.

## Wrong

```pascal
type
  TLevel = type SmallInt;

const
  LevelLow: TLevel = 0;
  LevelMiddle: TLevel = 1;
  LevelHigh: TLevel = 2;

function IsUrgent(ALevel: TLevel): Boolean;
begin
  Result := ALevel = LevelHigh;
end;
```

## Right

```pascal
type
  TLevel = (lvLow, lvMiddle, lvHigh);

function IsUrgent(ALevel: TLevel): Boolean;
begin
  Result := ALevel = lvHigh;
end;
```
