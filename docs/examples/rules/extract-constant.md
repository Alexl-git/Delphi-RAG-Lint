---
rule: extract-constant
no-proof: the rule answers only when you ask for its fix at one place in the source
---

# extract-constant

The number says nothing about itself, and the next developer changes only one of the three places. A constant has a name and one place.

## Wrong

```pascal
function IsFull(ACount: Integer): Boolean;
begin
  Result := ACount >= 25;
end;
```

## Right

```pascal
const
  MaxSeats = 25;

function IsFull(ACount: Integer): Boolean;
begin
  Result := ACount >= MaxSeats;
end;
```
