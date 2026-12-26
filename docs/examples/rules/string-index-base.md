---
rule: string-index-base
---

# string-index-base

String positions start at 1. Delete with index 0 deletes nothing at all, so the first characters stay where they are.

## Wrong

```pascal
procedure DropPrefix(var ACode: string);
begin
  Delete(ACode, 0, 3);
end;
```

## Right

```pascal
procedure DropPrefix(var ACode: string);
begin
  Delete(ACode, 1, 3);
end;
```
