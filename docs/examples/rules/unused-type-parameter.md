---
rule: unused-type-parameter
---

# unused-type-parameter

A type parameter that nothing uses forces every caller to name a type that changes nothing.

## Wrong

```pascal
type
  TCounter<T> = class
    Count: Integer;
  end;
```

## Right

```pascal
type
  TCounter = class
    Count: Integer;
  end;
```

## Delphi 5

Delphi 5 has no generics (Delphi 2009 brought them).
