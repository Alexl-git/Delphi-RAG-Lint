---
rule: review-marker-malformed
---

# review-marker-malformed

dl:ok takes the id of a rule. With a misspelled word the marker suppresses nothing, and the finding comes back without a hint why.

## Wrong

```pascal
procedure ClearFlag(var AFlag: Boolean);
begin
  AFlag := False; // dl:ok reviewed_by_me
end;
```

## Right

```pascal
procedure ClearFlag(var AFlag: Boolean);
begin
  AFlag := False;
end;
```
