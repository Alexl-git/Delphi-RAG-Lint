---
rule: type-name-prefix
---

# type-name-prefix

Delphi types start with T, interfaces with I, exceptions with E. Without the prefix a type reads like a variable. A name that comes from a C header stays as it is: `RM_PROCESS_INFO`, `tagPOINT`, and `jpeg_source_mgr` in a unit that declares `cdecl`, `stdcall` or `external` routines.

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
