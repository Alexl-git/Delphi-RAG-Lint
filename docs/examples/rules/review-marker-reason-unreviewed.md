---
rule: review-marker-reason-unreviewed
---

# review-marker-reason-unreviewed

A reason without a date cannot be told from one that nobody has looked at for years.

## Wrong

```pascal
procedure Keep(var AValue: Integer);
begin
  AValue := AValue;  // dl:ok self-assignment@1f68 -- kept for the debugger
end;
```

## Right

```pascal
procedure Keep(var AValue: Integer);
begin
  Inc(AValue);
end;
```
