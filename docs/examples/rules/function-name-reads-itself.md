---
rule: function-name-reads-itself
also: pascal-style-result, unconditional-recursion
---

# function-name-reads-itself

On the right side of an assignment the function name can mean a call of the function. It then calls itself instead of reading the value built so far.

## Wrong

```pascal
function NextDepth: Integer;
begin
  NextDepth := 1;
  NextDepth := NextDepth + 1;
end;
```

## Right

```pascal
function NextDepth: Integer;
begin
  Result := 1;
  Result := Result + 1;
end;
```
