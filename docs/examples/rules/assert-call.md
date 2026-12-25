---
rule: assert-call
---

# assert-call

When the test fails at the customer, "Assertion failure" and a line number is all you get. One sentence says what went wrong.

## Wrong

```pascal
procedure SetPageSize(ARows: Integer);
begin
  Assert(ARows > 0);
  Writeln(ARows);
end;
```

## Right

```pascal
procedure SetPageSize(ARows: Integer);
begin
  Assert(ARows > 0, 'SetPageSize: the number of rows must be positive');
  Writeln(ARows);
end;
```
