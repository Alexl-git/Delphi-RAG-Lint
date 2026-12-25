---
rule: not-comparison-precedence
---

# not-comparison-precedence

not binds stronger than =. The line negates the number first and compares the result, so the test means something else.

## Wrong

```pascal
function IsNotZero(AFlags: Integer): Boolean;
begin
  Result := not AFlags = 0;
end;
```

## Right

```pascal
function IsNotZero(AFlags: Integer): Boolean;
begin
  Result := AFlags <> 0;
end;
```
