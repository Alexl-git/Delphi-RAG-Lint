---
rule: empty-procedure-body
---

# empty-procedure-body

The caller believes that the order was saved. A routine that is not written yet should say so loudly.

## Wrong

```pascal
procedure SaveOrder(ANumber: Integer);
begin
end;
```

## Right

```pascal
procedure SaveOrder(ANumber: Integer);
begin
  Writeln('Order ', ANumber, ' saved');
end;
```
