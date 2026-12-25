---
rule: enum-ordinal-cast
---

# enum-ordinal-cast

What is state 2? And when somebody puts a new state in front, 2 means something else, without any message from the compiler.

## Wrong

```pascal
type
  TOrderState = (osOpen, osShipped, osPaid);

function IsPaid(AState: TOrderState): Boolean;
begin
  Result := Ord(AState) = 2;
end;
```

## Right

```pascal
type
  TOrderState = (osOpen, osShipped, osPaid);

function IsPaid(AState: TOrderState): Boolean;
begin
  Result := AState = osPaid;
end;
```
