---
rule: reserved-word-identifier
wrong-no-compile: a reserved word cannot name a field
---

# reserved-word-identifier

A reserved word cannot be a name. The compiler stops with E2029 and a message that often points past the real cause.

## Wrong

```pascal
type
  TOptions = record
    Library: string;
    Count: Integer;
  end;
```

## Right

```pascal
type
  TOptions = record
    LibraryName: string;
    Count: Integer;
  end;
```
