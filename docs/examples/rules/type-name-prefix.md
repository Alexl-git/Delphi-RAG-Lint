---
rule: type-name-prefix
---

# type-name-prefix

Delphi types start with T, interfaces with I, exceptions with E. Without the prefix a type reads like a variable.

## Wrong

```pascal
type
  Customer = class
  end;
```

## Right

```pascal
type
  TCustomer = class
  end;
```
