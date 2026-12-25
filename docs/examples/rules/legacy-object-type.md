---
rule: legacy-object-type
---

# legacy-object-type

The old object type has no reference semantics and no full support in newer language features. A record or a class does the job.

## Wrong

```pascal
type
  TPoint3 = object
    X, Y, Z: Integer;
  end;
```

## Right

```pascal
type
  TPoint3 = record
    X, Y, Z: Integer;
  end;
```
