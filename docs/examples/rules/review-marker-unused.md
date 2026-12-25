---
rule: review-marker-unused
---

# review-marker-unused

A marker for a finding that no longer exists only misleads. The reader thinks the line has a known problem that was accepted.

## Wrong

```pascal
procedure Advance(var AValue: Integer);
begin
  Inc(AValue); // dl:ok self-assignment
end;
```

## Right

```pascal
procedure Advance(var AValue: Integer);
begin
  Inc(AValue);
end;
```
