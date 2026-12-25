---
rule: unused-enum-value
scope: project
---

# unused-enum-value

A value that nothing names is left over from a feature, or a case for it is missing.

## Wrong

```pascal
type
  TState = (stIdle, stBusy, stPaused);

function IsActive(AState: TState): Boolean;
begin
  Result := (AState = stBusy) and (AState <> stIdle);
end;
```

## Right

```pascal
type
  TState = (stIdle, stBusy);

function IsActive(AState: TState): Boolean;
begin
  Result := (AState = stBusy) and (AState <> stIdle);
end;
```
