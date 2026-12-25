---
rule: nonminimal-bool
---

# nonminimal-bool

A negated comparison has to be turned around in the head. The direct operator says it at once.

## Wrong

```pascal
function IsOther(AId, ACurrent: Integer): Boolean;
begin
  Result := not (AId = ACurrent);
end;
```

## Right

```pascal
function IsOther(AId, ACurrent: Integer): Boolean;
begin
  Result := AId <> ACurrent;
end;
```
