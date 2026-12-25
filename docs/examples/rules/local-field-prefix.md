---
rule: local-field-prefix
---

# local-field-prefix

By convention F marks a field and A a parameter. A local variable with that prefix makes the reader look for a field that does not exist.

## Wrong

```pascal
function Total(const AValues: array of Integer): Integer;
var
  FSum, Value: Integer;
begin
  FSum := 0;
  for Value in AValues do
    Inc(FSum, Value);
  Result := FSum;
end;
```

## Right

```pascal
function Total(const AValues: array of Integer): Integer;
var
  Sum, Value: Integer;
begin
  Sum := 0;
  for Value in AValues do
    Inc(Sum, Value);
  Result := Sum;
end;
```

## Delphi 5

for..in came with Delphi 2005; use an index loop before that.
