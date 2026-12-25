---
rule: not-in-precedence
---

# not-in-precedence

not binds stronger than in. The line negates the number first and then looks for it in the set.

## Wrong

```pascal
function IsOther(AKey: Byte): Boolean;
begin
  Result := not AKey in [1, 2];
end;
```

## Right

```pascal
function IsOther(AKey: Byte): Boolean;
begin
  Result := AKey not in [1, 2];
end;
```

## Delphi 5

The operator not in is new in Delphi 13. Before that write not (AKey in [1, 2]).
