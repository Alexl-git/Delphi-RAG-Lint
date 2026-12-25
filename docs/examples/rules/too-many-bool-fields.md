---
rule: too-many-bool-fields
---

# too-many-bool-fields

Many flags allow combinations that must never happen. A set or a state type names the valid ones.

## Wrong

```pascal
type
  TOrder = class
    IsNew, IsOpen, IsPaid, IsPacked, IsShipped, IsClosed: Boolean;
  end;
```

## Right

```pascal
type
  TOrderState = (osNew, osOpen, osPaid, osPacked, osShipped, osClosed);

  TOrder = class
    State: TOrderState;
  end;
```
