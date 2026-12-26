---
rule: needless-exit
---

# needless-exit

The routine ends there anyway. `Exit(Result)` as the last statement gives the function the value it has already. A plain `Exit` there is reported by `redundant-continue-exit`.

## Wrong

```pascal
function Twice(AValue: Integer): Integer;
begin
  Result := AValue * 2;
  Exit(Result);
end;
```

## Right

```pascal
function Twice(AValue: Integer): Integer;
begin
  Result := AValue * 2;
end;
```
