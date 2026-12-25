---
rule: todo-comment
also: compiler-magic-comments
---

# todo-comment

An open-work note in the source is easily forgotten. A ticket number keeps it in the list of work.

## Wrong

```pascal
procedure Save(var ADirty: Boolean);
begin
  // TODO: handle the error
  ADirty := False;
end;
```

## Right

```pascal
procedure Save(var ADirty: Boolean);
begin
  // Errors are reported by the caller.
  ADirty := False;
end;
```
