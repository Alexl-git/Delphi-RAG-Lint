---
rule: review-marker-stale
also: self-assignment
---

# review-marker-stale

The hash in a dl:ok marker belongs to the line as it was reviewed. After a change the review no longer counts, and the finding comes back until somebody looks again.

## Wrong

```pascal
procedure Keep(var AValue: Integer);
begin
  AValue := AValue; // dl:ok self-assignment@1f2e
end;
```

## Right

```pascal
procedure Keep(var AValue: Integer);
begin
  Inc(AValue);
end;
```
