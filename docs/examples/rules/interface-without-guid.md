---
rule: interface-without-guid
---

# interface-without-guid

Supports and the as operator need the GUID. Without it they cannot ask an object for this interface.

## Wrong

```pascal
type
  IPrintable = interface
    procedure Print;
  end;
```

## Right

```pascal
type
  IPrintable = interface
    ['{3F7A1B62-8C4D-4E29-B5A0-91D6C2E8F043}']
    procedure Print;
  end;
```
