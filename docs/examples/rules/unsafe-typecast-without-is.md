---
rule: unsafe-typecast-without-is
---

# unsafe-typecast-without-is

A hard cast is not checked. When the object is of another class, the program reads wrong memory.

## Wrong

```pascal
type
  TShape = class
  end;

  TCircle = class(TShape)
    Radius: Double;
  end;

function RadiusOf(AShape: TShape): Double;
begin
  Result := TCircle(AShape).Radius;
end;
```

## Right

```pascal
type
  TShape = class
  end;

  TCircle = class(TShape)
    Radius: Double;
  end;

function RadiusOf(AShape: TShape): Double;
begin
  Result := (AShape as TCircle).Radius;
end;
```
