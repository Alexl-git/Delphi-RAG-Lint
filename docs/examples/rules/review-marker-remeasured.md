---
rule: review-marker-remeasured
no-proof: the marker must carry the check value of an old version, computed for exactly this routine
---

# review-marker-remeasured

The review still counts, but its check value was made by an old version. Write it again with `drag-lint allow`, so that the next change of the routine is noticed.

## Wrong

```pascal
function Total(ACount: Integer): Integer; // dl:ok cyclomatic-complexity@1f3a -- REVIEWED: one branch for each price
begin
  Result := if ACount > 10 then ACount * 2 else ACount * 3;
end;
```

## Right

```pascal
function Total(ACount: Integer): Integer; // dl:ok cyclomatic-complexity@8c41 -- REVIEWED: one branch for each price
begin
  Result := if ACount > 10 then ACount * 2 else ACount * 3;
end;
```

## Delphi 5

The `if` expression came with Delphi 13. In older versions use an if statement with two assignments.
