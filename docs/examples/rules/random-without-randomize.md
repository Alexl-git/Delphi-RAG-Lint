---
rule: random-without-randomize
scope: project
---

# random-without-randomize

Without Randomize the sequence starts the same way in every run. The "random" value is the same after each start.

## Wrong

```pascal
function Roll: Integer;
begin
  Result := Random(6) + 1;
end;
```

## Right

```pascal
function Roll: Integer;
begin
  Result := Random(6) + 1;
end;

procedure Start;
begin
  Randomize;
end;
```
