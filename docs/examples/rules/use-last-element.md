---
rule: use-last-element
units: System.Classes
---

# use-last-element

Last says what is meant and cannot be off by one.

## Wrong

```pascal
function Newest(AItems: TList): Pointer;
begin
  Result := AItems[AItems.Count - 1];
end;
```

## Right

```pascal
function Newest(AItems: TList): Pointer;
begin
  Result := AItems.Last;
end;
```
