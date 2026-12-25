---
rule: guid-on-generic-interface
---

# guid-on-generic-interface

All instantiations of a generic interface get the same GUID. Supports cannot tell a validator of strings from one of numbers and returns the wrong one.

## Wrong

```pascal
type
  IValidator<T> = interface
    ['{8C0F4B2A-1D53-4E7B-9C64-2A7E5B3F1D90}']
    function IsValid(const AValue: T): Boolean;
  end;
```

## Right

```pascal
type
  IValidator<T> = interface
    function IsValid(const AValue: T): Boolean;
  end;
```
