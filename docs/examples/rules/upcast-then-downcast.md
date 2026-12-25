---
rule: upcast-then-downcast
scope: project
---

# upcast-then-downcast

The inner cast adds nothing, and the outer one is an unchecked narrowing that hides the real type of the variable.

## Wrong

```pascal
type
  TShape = class
  end;

  TCircle = class(TShape)
    Radius: Double;
  end;

function RadiusOf(ACircle: TCircle): Double;
begin
  Result := TCircle(TShape(ACircle)).Radius;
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

function RadiusOf(ACircle: TCircle): Double;
begin
  Result := ACircle.Radius;
end;
```
