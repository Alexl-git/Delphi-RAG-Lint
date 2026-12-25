---
rule: hides-ancestor-virtual
---

# hides-ancestor-virtual

Without override the method does not replace the virtual one. A call through the base class still runs the old code.

## Wrong

```pascal
type
  TShape = class
  public
    function Area: Double; virtual;
  end;

  TSquare = class(TShape)
  protected
    FSide: Double;
  public
    function Area: Double;
  end;

function TShape.Area: Double;
begin
  Result := 0;
end;

function TSquare.Area: Double;
begin
  Result := FSide * FSide;
end;
```

## Right

```pascal
type
  TShape = class
  public
    function Area: Double; virtual;
  end;

  TSquare = class(TShape)
  protected
    FSide: Double;
  public
    function Area: Double; override;
  end;

function TShape.Area: Double;
begin
  Result := 0;
end;

function TSquare.Area: Double;
begin
  Result := FSide * FSide;
end;
```
