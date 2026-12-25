---
rule: method-too-long
no-proof: the routine would need more lines than the threshold
no-compile: the parts are not declared
---

# method-too-long

A routine that does not fit on the screen is read in pieces. Variables set at the top are forgotten at the bottom, and parts cannot be tested alone.

## Wrong

```pascal
procedure ProcessOrder(AOrder: TOrder);
begin
  // validate, twenty lines
  // price, forty lines
  // store, thirty lines
  // print, fifty lines
end;
```

## Right

```pascal
procedure ProcessOrder(AOrder: TOrder);
begin
  Validate(AOrder);
  Price(AOrder);
  Store(AOrder);
  Print(AOrder);
end;
```
