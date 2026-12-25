---
rule: review-marker-placeholder-hash
also: self-assignment
---

# review-marker-placeholder-hash

A dl:ok marker needs the hash of the reviewed line. With a placeholder such as @0000 it suppresses nothing, and the finding stays although the line looks reviewed.

## Wrong

```pascal
procedure Keep(var AValue: Integer);
begin
  AValue := AValue; // dl:ok self-assignment@0000
end;
```

## Right

```pascal
procedure Keep(var AValue: Integer);
begin
  Inc(AValue);
end;
```
