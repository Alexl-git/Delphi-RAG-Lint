---
rule: repeated-string-literal
scope: project
---

# repeated-string-literal

A text typed in many places is changed in some of them and forgotten in others. One constant has one place to change.

## Wrong

```pascal
procedure Report;
begin
  Writeln('customer.name');
  Writeln('customer.name');
  Writeln('customer.name');
  Writeln('customer.name');
  Writeln('customer.name');
end;
```

## Right

```pascal
procedure Report;
const
  NAME_FIELD = 'customer.name';
begin
  Writeln(NAME_FIELD);
  Writeln(NAME_FIELD);
  Writeln(NAME_FIELD);
  Writeln(NAME_FIELD);
  Writeln(NAME_FIELD);
end;
```
