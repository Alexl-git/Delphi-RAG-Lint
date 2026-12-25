---
rule: grouped-declaration
---

# grouped-declaration

One line per name keeps changes small in version control and leaves room for a comment on each.

## Wrong

```pascal
procedure Swap(var ALeft, ARight: Integer);
var
  First, Second: Integer;
begin
  First := ALeft;
  Second := ARight;
  ALeft := Second;
  ARight := First;
end;
```

## Right

```pascal
procedure Swap(var ALeft: Integer;
  var ARight: Integer);
var
  First: Integer;
  Second: Integer;
begin
  First := ALeft;
  Second := ARight;
  ALeft := Second;
  ARight := First;
end;
```
