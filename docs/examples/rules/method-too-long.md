---
rule: method-too-long
config: {"thresholds": {"method-too-long": 5}}
---

# method-too-long

A routine that does not fit on the screen is read in pieces. Variables set at the top are forgotten at the bottom, and parts cannot be tested alone. The default limit is much higher; the example sets it to 5 lines.

## Wrong

```pascal
procedure ShowOrder;
begin
  Writeln('Order');
  Writeln('Customer');
  Writeln('Lines');
  Writeln('Total');
  Writeln('Thank you');
end;
```

## Right

```pascal
procedure ShowHead;
begin
  Writeln('Order');
  Writeln('Customer');
end;

procedure ShowOrder;
begin
  ShowHead;
  Writeln('Total');
end;
```
