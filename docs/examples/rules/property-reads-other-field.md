---
rule: property-reads-other-field
---

# property-reads-other-field

The property reads one field and writes another. A value that was set cannot be read back.

## Wrong

```pascal
type
  TSize = class
  private
    FWidth: Integer;
    FHeight: Integer;
  public
    property Width: Integer read FWidth write FWidth;
    property Height: Integer read FHeight write FWidth;
  end;
```

## Right

```pascal
type
  TSize = class
  private
    FWidth: Integer;
    FHeight: Integer;
  public
    property Width: Integer read FWidth write FWidth;
    property Height: Integer read FHeight write FHeight;
  end;
```
