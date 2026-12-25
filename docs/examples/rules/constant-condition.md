---
rule: constant-condition
---

# constant-condition

Somebody switched the test off to try something and forgot it. The line reads like a decision, but it is none.

## Wrong

```pascal
procedure Ship(APaid: Boolean);
begin
  if True then
    Writeln('shipped')
  else
    Writeln('waiting for ', APaid);
end;
```

## Right

```pascal
procedure Ship(APaid: Boolean);
begin
  if APaid then
    Writeln('shipped')
  else
    Writeln('waiting for payment');
end;
```
