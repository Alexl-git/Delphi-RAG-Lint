---
rule: contradictory-condition
---

# contradictory-condition

No number is below 1 and above 12 at the same time. The check never says no, and month 13 goes into the database.

## Wrong

```pascal
function IsBadMonth(AMonth: Integer): Boolean;
begin
  Result := (AMonth < 1) and (AMonth > 12);
end;
```

## Right

```pascal
function IsBadMonth(AMonth: Integer): Boolean;
begin
  Result := (AMonth < 1) or (AMonth > 12);
end;
```
