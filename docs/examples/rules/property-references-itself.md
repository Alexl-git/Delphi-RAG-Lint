---
rule: property-references-itself
wrong-no-compile: newer compilers may refuse the self reference
---

# property-references-itself

The property reads itself again and again until the stack overflows.

## Wrong

```pascal
type
  TCustomer = class
  public
    property Name: string read Name;
  end;
```

## Right

```pascal
type
  TCustomer = class
  private
    FName: string;
  public
    property Name: string read FName write FName;
  end;
```
