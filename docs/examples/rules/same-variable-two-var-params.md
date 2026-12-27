---
rule: same-variable-two-var-params
scope: project
---

# same-variable-two-var-params

Both parameters are the same variable inside the routine, so writing one changes the other while it is still needed.

## Wrong

```pascal
procedure Split(ATotal: Integer; var ALeft, ARight: Integer);
begin
  ALeft := ALeft + ATotal div 2;
  ARight := ARight + ATotal - ATotal div 2;
end;

function Half(ATotal: Integer): Integer;
begin
  Result := 0;
  Split(ATotal, Result, Result);
end;
```

## Right

```pascal
procedure Split(ATotal: Integer; var ALeft, ARight: Integer);
begin
  ALeft := ALeft + ATotal div 2;
  ARight := ARight + ATotal - ATotal div 2;
end;

function Half(ATotal: Integer): Integer;
var
  Rest: Integer;
begin
  Result := 0;
  Rest := 0;
  Split(ATotal, Result, Rest);
end;
```
