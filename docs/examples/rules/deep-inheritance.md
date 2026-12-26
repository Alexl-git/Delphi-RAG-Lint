---
rule: deep-inheritance
scope: project
---

# deep-inheritance

Who wants to know what Draw does reads eight classes. A change at the top moves all of them, and nobody can foresee how. Give the class the parts it needs instead of one more ancestor.

## Wrong

```pascal
type
  TItem = class
  end;

  TNamedItem = class(TItem)
  end;

  TColoredItem = class(TNamedItem)
  end;

  TFramedItem = class(TColoredItem)
  end;

  TScaledItem = class(TFramedItem)
  end;

  TRotatedItem = class(TScaledItem)
  end;

  TShadowItem = class(TRotatedItem)
  end;

  TPrintedItem = class(TShadowItem)
  end;
```

## Right

```pascal
type
  TItemStyle = record
    Name: string;
    Color: Integer;
    Scale: Double;
    Angle: Double;
    HasFrame: Boolean;
    HasShadow: Boolean;
  end;

  TItem = class
  strict private
    FStyle: TItemStyle;
  public
    property Style: TItemStyle read FStyle write FStyle;
  end;

  TPrintedItem = class(TItem)
  end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
