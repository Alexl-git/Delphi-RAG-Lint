---
rule: var-param-never-written
scope: project
---

# var-param-never-written

A var parameter says that the routine changes the value. When it never does, the reader and the caller are misled.

## Wrong

```pascal
procedure Show(var ACount: Integer);
begin
  Writeln(ACount);
end;
```

## Right

```pascal
procedure Show(ACount: Integer);
begin
  Writeln(ACount);
end;
```
