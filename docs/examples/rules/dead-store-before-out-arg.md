---
rule: dead-store-before-out-arg
scope: project
---

# dead-store-before-out-arg

An out parameter is always written by the routine. The 5 is never seen by anybody, though the reader believes that it is the default.

## Wrong

```pascal
procedure ReadLimit(out ALimit: Integer);
begin
  ALimit := 3;
end;

function CurrentLimit: Integer;
var
  Limit: Integer;
begin
  Limit := 5;
  ReadLimit(Limit);
  Result := Limit;
end;
```

## Right

```pascal
procedure ReadLimit(out ALimit: Integer);
begin
  ALimit := 3;
end;

function CurrentLimit: Integer;
var
  Limit: Integer;
begin
  ReadLimit(Limit);
  Result := Limit;
end;
```
