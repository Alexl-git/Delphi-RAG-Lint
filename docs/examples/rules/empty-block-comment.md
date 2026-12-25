---
rule: empty-block-comment
---

# empty-block-comment

Somebody wanted to write something and did not. The reader stops and finds nothing.

## Wrong

```pascal
procedure PrintTotal(ATotal: Integer);
begin
  { }
  Writeln('Total: ', ATotal);
end;
```

## Right

```pascal
procedure PrintTotal(ATotal: Integer);
begin
  Writeln('Total: ', ATotal);
end;
```
