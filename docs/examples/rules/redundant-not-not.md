---
rule: redundant-not-not
---

# redundant-not-not

Two negations cancel each other. Usually one of them is left over from a change, so check which condition was meant.

## Wrong

```pascal
function CanSave(AModified: Boolean): Boolean;
begin
  Result := not not AModified;
end;
```

## Right

```pascal
function CanSave(AModified: Boolean): Boolean;
begin
  Result := AModified;
end;
```
