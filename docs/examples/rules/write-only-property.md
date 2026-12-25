---
rule: write-only-property
---

# write-only-property

A value that can be set but not read surprises the caller, who cannot check or copy it.

## Wrong

```pascal
type
  TItem = class
  private
    FName: string;
  public
    property Name: string write FName;
  end;
```

## Right

```pascal
type
  TItem = class
  private
    FName: string;
  public
    property Name: string read FName write FName;
  end;
```
